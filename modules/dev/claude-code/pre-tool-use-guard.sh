# PreToolUse hook. Exit 2 blocks the tool call and feeds stderr back to Claude. A
# permissionDecision of "ask" on stdout makes Claude Code ask the user, even in auto mode.
# DENIED_COMMANDS / ASKED_COMMANDS: newline-separated command word sequences (e.g. "git push").
# A denied command blocks the call even when the same call also has an asked one.
# GUARDED_READS / GUARDED_EDITS: newline-separated globs. Globs without "/" match the basename.
#
# Bash commands are parsed with shfmt, so a guarded word only counts where bash runs it as a
# command, not inside a quoted argument or a heredoc fed to cat or git. Strings handed to a shell
# (bash -c, eval, ssh, watch, heredocs and here-strings fed to a shell) are parsed again, and
# commands that another command runs (nix develop -c, find -exec) are checked as commands too.
# If parsing fails, the command is scanned as plain text instead.
#
# Any other gh command asks unless GH_READ_COMMANDS lists it or it only asks for --help, so gh
# subcommands added later ask too.
#
# Writes to GitHub go through without asking only for the allowed repositories (ALLOWED_REPOS and
# the owner/repo lines of ALLOWED_REPOS_FILE). The target must be spelled out, not taken from the
# current directory, wherever the command allows it:
# - REPO_COMMANDS (gh pr create, ...) need `-R owner/repo` and are blocked without it, so Claude
#   adds it. An unlisted repository, a URL to one, GH_REPO or GH_HOST asks.
# - `gh api` that writes needs a literal `repos/owner/repo/{issues,pulls}/...` endpoint (no
#   placeholders), a method other than DELETE, and not the merge endpoint. graphql writes ask.
# - `git push` cannot name the repository, so its remote is resolved in the hook's cwd. It asks
#   when the command may run elsewhere (cd, -C, GIT_*), and for force, delete, mirror and prune.

set -E
# A failing guard must not let the tool call through (any exit status but 2 does).
trap 'echo "BLOCKED: the guard itself failed" >&2; exit 2' ERR

input=$(cat)
tool=$(jq -r '.tool_name // ""' <<<"$input")
cwd=$(jq -r '.cwd // ""' <<<"$input")

block() {
  echo "BLOCKED: $1" >&2
  exit 2
}

# Asks are collected and reported at the end, so that a later denied command still blocks.
asks=()
ask() {
  asks+=("$1")
}

matches_glob() {
  local path=$1 glob
  while IFS= read -r glob; do
    [[ -z $glob ]] && continue
    if [[ $glob == */* ]]; then
      # shellcheck disable=SC2053
      [[ $path == $glob ]] && return 0
    else
      # shellcheck disable=SC2053
      [[ ${path##*/} == $glob ]] && return 0
    fi
  done <<<"$2"
  return 1
}

# Words that may come before the command itself: assignments, wrappers and their options,
# durations (timeout 5), and a path prefix.
wrappers='env|command|exec|nohup|time|timeout|xargs|builtin|sudo|doas|nice|setsid|stdbuf|caffeinate'
# Wrapper options that take a separate argument (env -C dir, env -u NAME, timeout -s KILL, ...).
arg_options='-C|-u|-S|-s|-k|-I|-L|-P|-E|-d|-a|-n|--chdir|--unset|--split-string|--signal|--kill-after'
prefix="(([A-Za-z_][A-Za-z0-9_]*=[^[:space:]]*|$wrappers|($arg_options)[[:space:]]+[^[:space:]]+|-[^[:space:]]+|[0-9]+[smhd]?)[[:space:]]+)*([^[:space:]]*/)?"
# Options (with an optional argument) allowed between words, e.g. "git -C dir push" and
# "cargo +nightly publish".
word_sep='([[:space:]]+[-+][^[:space:]]+([[:space:]]+[^-[:space:]][^[:space:]]*)?)*[[:space:]]+'

mapfile -t denied_names < <(grep . <<<"$DENIED_COMMANDS")
denied_patterns=("${denied_names[@]// /$word_sep}")
mapfile -t asked_names < <(grep . <<<"$ASKED_COMMANDS")
asked_patterns=("${asked_names[@]// /$word_sep}")
mapfile -t repo_names < <(grep . <<<"$REPO_COMMANDS")
repo_patterns=("${repo_names[@]// /$word_sep}")
mapfile -t gh_read_names < <(grep . <<<"$GH_READ_COMMANDS")
gh_read_patterns=("${gh_read_names[@]// /$word_sep}")
push_pattern="git${word_sep}push"

# Lowercase owner/repo lines. The file is optional and kept out of the Nix store.
allowed_list=$(
  {
    printf '%s\n' "$ALLOWED_REPOS"
    if [[ -r $ALLOWED_REPOS_FILE ]]; then cat -- "$ALLOWED_REPOS_FILE"; fi
  } | sed 's/#.*//' | tr -d '[:blank:]' | tr '[:upper:]' '[:lower:]'
)

repo_listed() {
  [[ $1 =~ ^[A-Za-z0-9._-]+/[A-Za-z0-9._-]+$ ]] && grep -qxF -- "${1,,}" <<<"$allowed_list"
}

# owner/repo of a github.com URL (https, ssh or scp-like), or nothing.
url_repo() {
  local re='^(https?://|ssh://)?([^@/]+@)?(www\.)?github\.com[:/]([^/]+)/([^/?#]+)'
  if [[ $1 =~ $re ]]; then
    local repo=${BASH_REMATCH[5]}
    printf '%s/%s\n' "${BASH_REMATCH[4]}" "${repo%.git}"
  fi
}

# Checked once the whole command is known: whether it touches GitHub, and whether it may move
# away from the hook's cwd before a git push runs.
github_write=0
dir_changed=0
push_lines=()

# A REPO_COMMANDS line ($1) for the command named $2.
check_repo_command() {
  local name=$2 w i repo url
  local -a words targets=() urls=()
  read -ra words <<<"$1"
  if [[ " $1 " == *" --help "* ]]; then return; fi
  github_write=1
  for ((i = 0; i < ${#words[@]}; i++)); do
    w=${words[i]}
    case $w in
    -R | --repo) targets+=("${words[i + 1]:-}") ;;
    --repo=*) targets+=("${w#--repo=}") ;;
    -R*) targets+=("${w#-R}") ;;
    http://* | https://* | ssh://* | git@*) urls+=("$w") ;;
    GH_REPO=* | GH_HOST=*) ask "\`$name\` with \`${w%%=*}\` needs the user's confirmation." ;;
    esac
  done
  if ((${#targets[@]} == 0)); then
    block "\`$name\` must name its repository with \`-R owner/repo\` instead of relying on the current directory."
  fi
  for repo in "${targets[@]}"; do
    repo_listed "$repo" ||
      ask "\`$name\` on \`$repo\` needs the user's confirmation (not an allowed repository)."
  done
  for url in "${urls[@]}"; do
    repo_listed "$(url_repo "$url")" ||
      ask "\`$name\` with \`$url\` needs the user's confirmation (not an allowed repository)."
  done
}

# A `gh api` write, as JSON from the AST filter: {method, pos: [positional args], host}.
check_gh_api() {
  local method endpoint count host repo resource
  github_write=1
  method=$(jq -r '.method' <<<"$1")
  endpoint=$(jq -r '.pos[0] // ""' <<<"$1")
  count=$(jq -r '.pos | length' <<<"$1")
  host=$(jq -r '.host' <<<"$1")
  local why="\`gh api -X $method $endpoint\` needs the user's confirmation"
  if [[ $host == true || $count != 1 ]]; then
    ask "$why."
    return
  fi
  endpoint=${endpoint#/}
  local re='^repos/([^/]+/[^/]+)/((issues|pulls)(/[^?]*)?)(\?.*)?$'
  if [[ $endpoint == *..* || $endpoint == *%* || $endpoint == *[{}\\]* ]] || ! [[ $endpoint =~ $re ]]; then
    ask "$why (without asking, only issues and pulls endpoints written as repos/owner/repo/...)."
    return
  fi
  repo=${BASH_REMATCH[1]}
  resource=${BASH_REMATCH[2]}
  if ! repo_listed "$repo"; then
    ask "$why (not an allowed repository)."
  elif [[ $method == DELETE ]]; then
    ask "$why (DELETE)."
  elif [[ $resource =~ ^pulls/[^/]+/merge/?$ ]]; then
    ask "$why (merging)."
  fi
}

# The remote URLs a push to $1 (a remote name or URL; empty for the default) may go to.
push_urls() {
  local remote
  if [[ $1 == */* || $1 == *:* ]]; then
    printf '%s\n' "$1"
  elif [[ -n $1 ]]; then
    git -C "$cwd" remote get-url --push --all "$1" 2>/dev/null || true
  else
    # Which remote a bare push uses depends on config, so every remote must be allowed.
    while IFS= read -r remote; do
      if [[ -n $remote ]]; then push_urls "$remote"; fi
    done < <(git -C "$cwd" remote 2>/dev/null || true)
  fi
}

# A `git push` line.
check_push() {
  local w i start=-1 remote='' positional=0 only_args=0 value=0 url found=0
  local -a words
  read -ra words <<<"$1"
  for i in "${!words[@]}"; do
    if [[ ${words[i]} == push ]]; then
      start=$i
      break
    fi
  done
  if ((start < 1)) || [[ ${words[start - 1]##*/} != git ]]; then
    ask "\`git push\` with options before \`push\` needs the user's confirmation."
    return
  fi
  for w in "${words[@]:start+1}"; do
    if ((value)); then
      value=0
      continue
    fi
    if ((!only_args)); then
      case $w in
      --) only_args=1 && continue ;;
      -o | --push-option) value=1 && continue ;;
      --force* | --delete | --mirror | --prune)
        ask "\`git push $w\` needs the user's confirmation."
        continue
        ;;
      --repo* | --receive-pack* | --exec*)
        ask "\`git push $w\` needs the user's confirmation."
        continue
        ;;
      --*) continue ;;
      -*)
        if [[ $w == *[fd]* ]]; then ask "\`git push $w\` needs the user's confirmation."; fi
        if [[ $w == *o ]]; then value=1; fi
        continue
        ;;
      esac
    fi
    if ((positional == 0)); then
      remote=$w
    elif [[ $w == [+:]* ]]; then
      ask "\`git push\` with the refspec \`$w\` needs the user's confirmation."
    fi
    positional=$((positional + 1))
  done
  if [[ -z $cwd ]]; then
    ask "\`git push\` needs the user's confirmation (unknown directory)."
    return
  fi
  while IFS= read -r url; do
    [[ -z $url ]] && continue
    found=1
    repo_listed "$(url_repo "$url")" ||
      ask "\`git push\` to \`$url\` needs the user's confirmation (not an allowed repository)."
  done < <(push_urls "$remote")
  if ((!found)); then
    ask "\`git push\` needs the user's confirmation (no remote URL found)."
  fi
}

# One simple command, its words joined by single spaces.
check_command_line() {
  local i
  for i in "${!denied_patterns[@]}"; do
    if [[ $1 =~ ^$prefix${denied_patterns[i]}([[:space:]]|$) ]]; then
      block "\`${denied_names[i]}\` is not allowed."
    fi
  done
  for i in "${!asked_patterns[@]}"; do
    if [[ $1 =~ ^$prefix${asked_patterns[i]}([[:space:]]|$) ]]; then
      ask "\`${asked_names[i]}\` needs the user's confirmation."
    fi
  done
  local known=0
  for i in "${!repo_patterns[@]}"; do
    if [[ $1 =~ ^$prefix${repo_patterns[i]}([[:space:]]|$) ]]; then
      check_repo_command "$1" "${repo_names[i]}"
      known=1
    fi
  done
  for i in "${!gh_read_patterns[@]}"; do
    if [[ $1 =~ ^$prefix${gh_read_patterns[i]}([[:space:]]|$) ]]; then known=1; fi
  done
  if [[ $1 =~ ^${prefix}gh([[:space:]]|$) ]] && ((!known)) && [[ " $1 " != *" --help "* ]]; then
    ask "\`gh\` commands other than the known read-only ones need the user's confirmation."
  fi
  if [[ $1 =~ ^$prefix$push_pattern([[:space:]]|$) ]]; then
    push_lines+=("$1")
  fi
  # Anything that may run a later git push in another directory or on another host.
  if [[ $1 =~ ^$prefix(cd|pushd|popd|direnv|ssh)([[:space:]]|$) ||
    $1 =~ (^|[[:space:]])(-C|--chdir(=[^[:space:]]*)?|-execdir|-okdir)([[:space:]]|$) ]]; then
    dir_changed=1
  fi
}

check_path() {
  if matches_glob "$1" "$GUARDED_READS"; then
    block "Accessing \`$1\` is not allowed."
  fi
}

# Fallback for commands shfmt cannot parse: a guarded word counts after any separator or quote.
scan_text() {
  local cmd=$1 i token
  local start='(^|[;&|({`!"'"'"']|\$\()[[:space:]]*'
  for i in "${!denied_patterns[@]}"; do
    if grep -qE "$start$prefix${denied_patterns[i]}([[:space:]]|$|[;&|)\`\"'])" <<<"$cmd"; then
      block "\`${denied_names[i]}\` is not allowed."
    fi
  done
  for i in "${!asked_patterns[@]}"; do
    if grep -qE "$start$prefix${asked_patterns[i]}([[:space:]]|$|[;&|)\`\"'])" <<<"$cmd"; then
      ask "\`${asked_names[i]}\` needs the user's confirmation."
    fi
  done
  # Without a parse, whether gh writes and where is unknown.
  if grep -qE "$start${prefix}gh([[:space:]]|$|[;&|)\`\"'])" <<<"$cmd"; then
    ask "\`gh\` needs the user's confirmation."
  fi
  if grep -qE "$start$prefix$push_pattern([[:space:]]|$|[;&|)\`\"'])" <<<"$cmd"; then
    ask "\`git push\` needs the user's confirmation."
  fi
  while IFS= read -r token; do
    if [[ -n $token ]]; then check_path "$token"; fi
  done < <(tr -s '[:space:];|&<>()`"'"'"'' '\n' <<<"$cmd")
}

# Turns the shfmt AST into NUL-separated items:
#   line:<words of a simple command, or of a command it runs>  path:<a word or redirect target>
#   script:<text a shell runs>  ask:<why the command needs confirmation>
#   ghapi:<a gh api write as {method, pos, host}>
# Parts of a word only known at run time (variables, command substitutions) become "_".
# shellcheck disable=SC2016
ast_filter='
  def text:
    [ .Parts[]?
      | if .Type == "Lit" then .Value | gsub("\\\\(?<c>.)"; "\(.c)")
        elif .Type == "SglQuoted" then .Value
        elif .Type == "DblQuoted" then [ .Parts[]? | if .Type == "Lit" then .Value else "_" end ] | add // ""
        else "_" end
    ] | add // "";
  def shells: "bash", "sh", "zsh", "dash", "ksh", "fish";
  def base: sub(".*/"; "");
  def is_wrapper: test("^([A-Za-z_][A-Za-z0-9_]*=|-|[0-9]+[smhd]?$)") or (base | test("^(\($wrappers))$"));
  def takes_arg: IN($arg_options | split("|")[]);
  # The words from the command itself on, past assignments, wrappers and their options.
  def command_words:
    . as $w
    | (reduce range(length) as $i ({skip: false, at: null};
        if .at != null then .
        elif .skip then .skip = false
        elif $w[$i] | is_wrapper then .skip = ($w[$i] | takes_arg)
        else .at = $i end)
      | .at) as $i
    | if $i == null then [] else $w[$i:] end;
  # The words after the first of $flags.
  def after($flags): (map(IN($flags[])) | index(true)) as $k | if $k == null then empty else .[$k + 1:] end;
  # The command after each of $flags, up to the first of $ends (find -exec cmd {} ;).
  def exec_args($flags; $ends):
    . as $w
    | range(length) as $i
    | select($w[$i] | IN($flags[]))
    | $w[$i + 1:]
    | .[:map(IN($ends[])) | index(true) // length];
  # The command that a command runs, as words.
  def inner_command:
    command_words as $w
    | ($w[0] // "" | base) as $cmd
    | if $cmd == "nix" then $w | after(["-c", "--command"])
      elif $cmd == "direnv" and $w[1] == "exec" then $w[3:]
      elif $cmd == "mise" and ($w[1] | IN("exec", "x")) then $w | after(["--"])
      elif $cmd == "find" then $w | exec_args(["-exec", "-execdir", "-ok", "-okdir"]; [";", "+"])
      elif $cmd == "fd" then $w | exec_args(["-x", "--exec", "-X", "--exec-batch"]; [";"])
      else empty end;
  def commands: ., (inner_command | commands);
  def runs_scripts: any(commands | command_words | .[0] // "" | base; IN(shells, "ssh", "eval", "parallel"));
  def scripts:
    command_words as $w
    | ($w[0] // "" | base) as $cmd
    | if $cmd | IN(shells) then
        ($w | to_entries | map(select(.value | test("^-[A-Za-z]*c[A-Za-z]*$"))) | first | .key) as $k
        | if $k == null then empty else $w[$k + 1] // empty end
      elif $cmd == "eval" then $w[1:] | join(" ")
      elif $cmd == "nix-shell" then $w | after(["--run", "--command"]) | .[0] // empty
      elif $cmd == "mise" then $w | after(["-c", "--command"]) | .[0] // empty
      # These join their arguments into a shell command line, after options of unknown arity.
      elif $cmd | IN("ssh", "watch", "parallel") then range(1; $w | length) as $i | $w[$i:] | join(" ")
      else empty end;
  # gh api sends POST once fields are given, unless -X says otherwise. graphql always posts,
  # so there only mutations and queries read from a file count.
  def gh_api_writes:
    command_words as $w
    | ($w[0] // "" | base) == "gh" and $w[1] == "api"
    and ($w[2:] as $a
      | if any($a[]; . == "graphql") then
          any($a[]; test("mutation|=@|^--input(=|$)"))
        else
          [ range($a | length) as $i
            | if $a[$i] | IN("-X", "--method") then $a[$i + 1] // ""
              elif $a[$i] | test("^(-X|--method=)") then $a[$i] | sub("^(-X=?|--method=)"; "")
              else empty end
          ] as $methods
          | if $methods == [] then any($a[]; test("^-[fF]|^--(field|raw-field|input)(=|$)"))
            else any($methods[]; ascii_upcase | IN("GET", "HEAD") | not) end
        end);

  # The method, positional arguments and --hostname of a gh api write.
  def gh_api_item:
    command_words[2:] as $a
    | if any($a[]; . == "graphql") then
        "ask:`gh api graphql` that writes needs the user\u0027s confirmation."
      else
        ([ range($a | length) as $i
           | if $a[$i] | IN("-X", "--method") then $a[$i + 1] // ""
             elif $a[$i] | test("^(-X|--method=)") then $a[$i] | sub("^(-X=?|--method=)"; "")
             else empty end
         ] | last // "POST" | ascii_upcase) as $method
        | reduce $a[] as $x ({pos: [], host: false, skip: false};
            if .skip then .skip = false
            elif $x | IN("-X", "--method", "-f", "--raw-field", "-F", "--field", "-H", "--header",
                "--input", "-q", "--jq", "-t", "--template", "-p", "--preview", "--hostname", "--cache")
            then .skip = true | .host = (.host or $x == "--hostname")
            elif $x | startswith("--hostname=") then .host = true
            elif $x | startswith("-") then .
            else .pos += [$x] end)
        | "ghapi:" + ({method: $method, pos, host} | tojson)
      end;

  .. | objects
  | if .Type? == "CallExpr" then
      [ .Args[]? | text ] as $w
      | ($w | commands
          | "line:" + (map(gsub("\\s"; "_")) | join(" ")),
            (scripts | "script:" + .),
            (select(gh_api_writes) | gh_api_item))
      , ($w[] | "path:" + .)
    elif has("Cmd") and has("Redirs") then
      ((.Cmd.Type? == "CallExpr") and ([ .Cmd.Args[]? | text ] | runs_scripts)) as $shell
      | .Redirs[]
      | if .Hdoc then (if $shell then "script:" + (.Hdoc | text) else empty end)
        elif .Op == "<<<" then (if $shell then "script:" + (.Word | text) else empty end)
        else "path:" + (.Word | text) end
    else empty end
'

check_bash() {
  local cmd=$1 depth=$2 ast item
  if ((depth > 8)) || ! ast=$(shfmt -ln bash --to-json <<<"$cmd" 2>/dev/null); then
    scan_text "$cmd"
    return
  fi
  while IFS= read -r -d '' item; do
    case $item in
    line:*) check_command_line "${item#line:}" ;;
    path:*) check_path "${item#path:}" ;;
    script:*) check_bash "${item#script:}" $((depth + 1)) ;;
    ask:*) ask "${item#ask:}" ;;
    ghapi:*) check_gh_api "${item#ghapi:}" ;;
    esac
  done < <(jq --raw-output0 --arg wrappers "$wrappers" --arg arg_options "$arg_options" "$ast_filter" <<<"$ast")
}

case $tool in
Bash)
  command=$(jq -r '.tool_input.command // ""' <<<"$input")
  check_bash "$command" 0
  for line in "${push_lines[@]}"; do check_push "$line"; done
  if ((${#push_lines[@]} > 0)) && { ((dir_changed)) || [[ $command == *GIT_* ]]; }; then
    ask "\`git push\` that may run in another directory or with GIT_* variables needs the user's confirmation."
  fi
  if ((github_write)) && [[ $command == *GH_HOST* || $command == *GH_ENTERPRISE* ]]; then
    ask "A GitHub write with \`GH_HOST\` needs the user's confirmation."
  fi
  ;;
Read)
  path=$(jq -r '.tool_input.file_path // ""' <<<"$input")
  if matches_glob "$path" "$GUARDED_READS"; then
    block "Reading \`$path\` is not allowed."
  fi
  ;;
Edit | MultiEdit | Write | NotebookEdit)
  path=$(jq -r '.tool_input.file_path // .tool_input.notebook_path // ""' <<<"$input")
  if matches_glob "$path" "$GUARDED_EDITS"; then
    block "Editing \`$path\` is not allowed."
  fi
  ;;
esac

if ((${#asks[@]} > 0)); then
  jq -n --arg reason "$(printf '%s\n' "${asks[@]}" | sort -u)" \
    '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "ask", permissionDecisionReason: $reason}}'
fi
exit 0
