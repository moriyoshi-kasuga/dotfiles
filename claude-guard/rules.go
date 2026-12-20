package main

import (
	"encoding/json"
	"fmt"
	"path"
	"regexp"
	"strings"
)

type guard struct {
	cfg *Config
	// The directory the tool call runs in, from the hook input. git push resolves remotes there.
	cwd string
	v   verdict

	// Known once the whole Bash command is checked.
	pushes      [][]arg // arguments after `git push`
	dirChanged  bool    // a later git push may run elsewhere (cd, -C)
	githubWrite bool
}

func check(cfg *Config, input []byte) (*verdict, error) {
	var in struct {
		ToolName  string         `json:"tool_name"`
		Cwd       string         `json:"cwd"`
		ToolInput map[string]any `json:"tool_input"`
	}
	if err := json.Unmarshal(input, &in); err != nil {
		return nil, fmt.Errorf("reading the hook input: %w", err)
	}
	field := func(k string) string {
		s, _ := in.ToolInput[k].(string)
		return s
	}
	g := &guard{cfg: cfg, cwd: in.Cwd}
	switch in.ToolName {
	case "Bash":
		g.checkBash(field("command"))
	case "Read":
		g.checkPath("Reading", field("file_path"), cfg.Paths.Reads)
	case "Grep":
		g.checkPath("Searching", field("path"), cfg.Paths.Reads)
		g.checkPath("Searching", field("glob"), cfg.Paths.Reads)
	case "Glob":
		g.checkPath("Listing", field("path"), cfg.Paths.Reads)
	case "Edit", "MultiEdit", "Write":
		g.checkPath("Editing", field("file_path"), cfg.Paths.Edits)
	case "NotebookEdit":
		g.checkPath("Editing", field("notebook_path"), cfg.Paths.Edits)
	}
	return &g.v, nil
}

func (g *guard) checkBash(command string) {
	g.checkScript(command, 0)
	for _, p := range g.pushes {
		g.checkPush(p)
	}
	if len(g.pushes) > 0 && (g.dirChanged || redirectsGit(command)) {
		g.v.ask("`git push` that may run in another directory or with GIT_* variables needs the user's confirmation.")
	}
	if g.githubWrite && strings.Contains(command, "GH_HOST") {
		g.v.ask("A GitHub write with `GH_HOST` needs the user's confirmation.")
	}
}

var (
	gitVarRe = regexp.MustCompile(`GIT_[A-Za-z0-9_]*`)
	// GIT_* variables that do not change which repository git uses or where it pushes.
	gitHarmlessVars = set("GIT_EDITOR", "GIT_SEQUENCE_EDITOR", "GIT_PAGER", "GIT_TERMINAL_PROMPT",
		"GIT_AUTHOR_NAME", "GIT_AUTHOR_EMAIL", "GIT_AUTHOR_DATE",
		"GIT_COMMITTER_NAME", "GIT_COMMITTER_EMAIL", "GIT_COMMITTER_DATE")
)

// redirectsGit reports whether command mentions a GIT_* variable that may change where git
// push goes (GIT_DIR, GIT_CONFIG_*, GIT_SSH_COMMAND). Unknown ones count as well.
func redirectsGit(command string) bool {
	for _, name := range gitVarRe.FindAllString(command, -1) {
		if !gitHarmlessVars[name] {
			return true
		}
	}
	return false
}

var dirChangers = set("cd", "pushd", "popd", "direnv")

func (g *guard) checkCommand(c call) {
	args := c.args
	// A denied or asked command may also be one of the wrappers before the command (sudo).
	for p := 0; p <= c.start && p < len(args); p++ {
		for _, n := range g.cfg.denied {
			if matchName(args, p, n) {
				g.v.block("`%s` is not allowed.", strings.Join(n, " "))
			}
		}
		for _, n := range g.cfg.asked {
			if matchName(args, p, n) {
				g.v.ask("`%s` needs the user's confirmation.", strings.Join(n, " "))
			}
		}
	}
	for _, a := range args {
		if a == "-C" || a == "--chdir" || strings.HasPrefix(string(a), "--chdir=") {
			g.dirChanged = true
		}
	}

	w := c.words()
	if len(w) == 0 {
		return
	}
	switch name := w[0].base(); {
	case name == "gh":
		g.checkGh(w)
	case name == "git":
		g.checkGit(w)
	case dirChangers[name]:
		g.dirChanged = true
	}
}

// matchName reports whether the command name n (git push) starts at args[p]. Options may come
// between its words, with an argument each (git -C dir push, cargo +nightly publish).
func matchName(args []arg, p int, n []string) bool {
	if p >= len(args) || args[p].dynamic() || args[p].base() != n[0] {
		return false
	}
	return matchRest(args, p+1, n[1:])
}

func matchRest(args []arg, j int, rest []string) bool {
	if len(rest) == 0 {
		return true
	}
	if j >= len(args) {
		return false
	}
	if string(args[j]) == rest[0] && matchRest(args, j+1, rest[1:]) {
		return true
	}
	if t := string(args[j]); strings.HasPrefix(t, "-") || strings.HasPrefix(t, "+") {
		if matchRest(args, j+1, rest) {
			return true
		}
		if j+1 < len(args) && !strings.HasPrefix(string(args[j+1]), "-") && matchRest(args, j+2, rest) {
			return true
		}
	}
	return false
}

func matchAny(w []arg, list [][]string) []string {
	for _, n := range list {
		if matchName(w, 0, n) {
			return n
		}
	}
	return nil
}

func (g *guard) checkPath(verb, p string, globs []string) {
	if p != "" && matchesGlob(p, globs) {
		g.v.block("%s `%s` is not allowed.", verb, p)
	}
}

// checkBashPath blocks a word of a Bash command that is a guarded path.
func (g *guard) checkBashPath(a arg, globs ...[]string) {
	for _, gl := range globs {
		if matchesGlob(string(a), gl) {
			g.v.block("Accessing `%s` is not allowed.", a)
		}
	}
}

func matchesGlob(p string, globs []string) bool {
	for _, gl := range globs {
		target := path.Base(p)
		if strings.Contains(gl, "/") {
			target = p
		}
		if ok, _ := path.Match(gl, target); ok {
			return true
		}
	}
	return false
}
