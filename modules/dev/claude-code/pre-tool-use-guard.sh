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
# `gh api` asks when it writes, since any GitHub write can go through it.

set -E
# A failing guard must not let the tool call through (any exit status but 2 does).
trap 'echo "BLOCKED: the guard itself failed" >&2; exit 2' ERR

input=$(cat)
tool=$(jq -r '.tool_name // ""' <<<"$input")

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
prefix="(([A-Za-z_][A-Za-z0-9_]*=[^[:space:]]*|$wrappers|-[^[:space:]]+|[0-9]+[smhd]?)[[:space:]]+)*([^[:space:]]*/)?"
# Options (with an optional argument) allowed between words, e.g. "git -C dir push" and
# "cargo +nightly publish".
word_sep='([[:space:]]+[-+][^[:space:]]+([[:space:]]+[^-[:space:]][^[:space:]]*)?)*[[:space:]]+'

mapfile -t denied_names < <(grep . <<<"$DENIED_COMMANDS")
denied_patterns=("${denied_names[@]// /$word_sep}")
mapfile -t asked_names < <(grep . <<<"$ASKED_COMMANDS")
asked_patterns=("${asked_names[@]// /$word_sep}")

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
  while IFS= read -r token; do
    if [[ -n $token ]]; then check_path "$token"; fi
  done < <(tr -s '[:space:];|&<>()`"'"'"'' '\n' <<<"$cmd")
}

# Turns the shfmt AST into NUL-separated items:
#   line:<words of a simple command, or of a command it runs>  path:<a word or redirect target>
#   script:<text a shell runs>  ask:<why the command needs confirmation>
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
  # The words from the command itself on, past assignments and wrappers.
  def command_words: (map(is_wrapper) | index(false)) as $i | if $i == null then [] else .[$i:] end;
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

  .. | objects
  | if .Type? == "CallExpr" then
      [ .Args[]? | text ] as $w
      | ($w | commands
          | "line:" + (map(gsub("\\s"; "_")) | join(" ")),
            (scripts | "script:" + .),
            (select(gh_api_writes) | "ask:`gh api` that writes needs the user\u0027s confirmation (a method other than GET, or fields without -X GET)."))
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
    esac
  done < <(jq --raw-output0 --arg wrappers "$wrappers" "$ast_filter" <<<"$ast")
}

case $tool in
Bash)
  check_bash "$(jq -r '.tool_input.command // ""' <<<"$input")" 0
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
