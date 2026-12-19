package main

import (
	"io"
	"path"
	"regexp"
	"strings"

	"mvdan.cc/sh/v3/expand"
	"mvdan.cc/sh/v3/syntax"
)

// dynamicMark stands for the parts of a word only known at run time (variables, command
// substitutions). It survives being parsed again, so scripts handed to a shell keep it.
const dynamicMark = "__claude_guard_dynamic__"

// arg is one word of a command as bash would pass it, as far as it is known before running.
type arg string

func (a arg) dynamic() bool { return strings.Contains(string(a), dynamicMark) }

// base is the last path element, so that /usr/bin/sudo counts as sudo.
func (a arg) base() string { return path.Base(string(a)) }

func (a arg) String() string { return strings.ReplaceAll(string(a), dynamicMark, "_") }

var expandConfig = &expand.Config{
	Env: expand.FuncEnviron(func(string) string { return dynamicMark }),
	CmdSubst: func(w io.Writer, _ *syntax.CmdSubst) error {
		_, err := io.WriteString(w, dynamicMark)
		return err
	},
	ProcSubst: func(*syntax.ProcSubst) (string, error) { return dynamicMark, nil },
}

// word removes quotes and escapes, and replaces what is only known at run time with dynamicMark.
func word(w *syntax.Word) arg {
	s, err := expand.Literal(expandConfig, w)
	if err != nil {
		return dynamicMark
	}
	return arg(s)
}

func words(ws []*syntax.Word) []arg {
	out := make([]arg, len(ws))
	for i, w := range ws {
		out[i] = word(w)
	}
	return out
}

// call is a command as written: its words, and the index of the command itself past
// assignments, wrappers (env, timeout, xargs) and their options.
type call struct {
	args  []arg
	start int
}

func (c call) words() []arg { return c.args[c.start:] }

var (
	wrappers    = set("env", "command", "exec", "nohup", "time", "timeout", "xargs", "builtin", "sudo", "doas", "nice", "setsid", "stdbuf", "caffeinate")
	wrapperArgs = set("-C", "-u", "-S", "-s", "-k", "-I", "-L", "-P", "-E", "-d", "-a", "-n", "--chdir", "--unset", "--split-string", "--signal", "--kill-after")
	shells      = set("bash", "sh", "zsh", "dash", "ksh", "fish")
	assignRe    = regexp.MustCompile(`^[A-Za-z_][A-Za-z0-9_]*=`)
	durationRe  = regexp.MustCompile(`^[0-9]+[smhd]?$`)
)

func set(items ...string) map[string]bool {
	m := map[string]bool{}
	for _, s := range items {
		m[s] = true
	}
	return m
}

func commandStart(args []arg) int {
	skip := false
	for i, a := range args {
		switch {
		case skip:
			skip = false
		// `command -v sudo` only prints where sudo is.
		case a.base() == "command" && i+1 < len(args) && (args[i+1] == "-v" || args[i+1] == "-V"):
			return i
		case assignRe.MatchString(string(a)), wrappers[a.base()], durationRe.MatchString(string(a)):
		case wrapperArgs[string(a)]:
			skip = true
		case strings.HasPrefix(string(a), "-"):
		default:
			return i
		}
	}
	return len(args)
}

// expand returns the call for args, and for every command it runs (nix develop -c, pnpm exec).
func (g *guard) expand(args []arg) []call {
	c := call{args, commandStart(args)}
	out := []call{c}
	if inner := g.innerCommand(c.words()); len(inner) > 0 {
		out = append(out, g.expand(inner)...)
	}
	return out
}

// innerCommand returns the command that w runs, if w is a runner.
func (g *guard) innerCommand(w []arg) []arg {
	if len(w) == 0 {
		return nil
	}
	switch {
	case matchName(w, 0, []string{"nix", "develop"}), matchName(w, 0, []string{"nix", "shell"}):
		return after(w, "-c", "--command")
	case matchName(w, 0, []string{"nix", "run"}):
		// nix run nixpkgs#cargo -- publish runs cargo publish.
		for _, a := range w[2:] {
			if a == "--" {
				break
			}
			if _, attr, ok := strings.Cut(string(a), "#"); ok && !strings.HasPrefix(string(a), "-") {
				return append([]arg{arg(path.Base(strings.ReplaceAll(attr, ".", "/")))}, after(w, "--")...)
			}
		}
	case matchName(w, 0, []string{"direnv", "exec"}) && len(w) > 3:
		return w[3:]
	}
	for _, n := range g.cfg.runners {
		if !matchName(w, 0, n) {
			continue
		}
		rest := w[len(n):]
		if inner := after(rest, "--"); inner != nil {
			return inner
		}
		for i, a := range rest {
			if !strings.HasPrefix(string(a), "-") {
				return rest[i:]
			}
		}
	}
	return nil
}

// after returns the words after the first of flags.
func after(w []arg, flags ...string) []arg {
	for i, a := range w {
		for _, f := range flags {
			if string(a) == f {
				return w[i+1:]
			}
		}
	}
	return nil
}

var shellCRe = regexp.MustCompile(`^-[A-Za-z]*c[A-Za-z]*$`)

// script returns the text that w hands to a shell (bash -c, eval), if any.
func script(w []arg) (arg, bool) {
	if len(w) == 0 {
		return "", false
	}
	var rest []arg
	switch name := w[0].base(); {
	case shells[name]:
		for i, a := range w {
			if shellCRe.MatchString(string(a)) {
				rest = w[i+1:]
				break
			}
		}
	case name == "eval" && len(w) > 1:
		s := make([]string, len(w)-1)
		for i, a := range w[1:] {
			s[i] = string(a)
		}
		return arg(strings.Join(s, " ")), true
	case name == "nix-shell":
		rest = after(w, "--run", "--command")
	case name == "mise":
		rest = after(w, "-c", "--command")
	}
	if len(rest) == 0 {
		return "", false
	}
	return rest[0], true
}

// checkScript checks bash source. Scripts that bash syntax cannot parse, or that are nested
// too deep, need the user's confirmation.
func (g *guard) checkScript(text string, depth int) {
	f, err := syntax.NewParser(syntax.Variant(syntax.LangBash)).Parse(strings.NewReader(text), "")
	if err != nil || depth > 8 {
		g.v.ask("A command the guard cannot parse needs the user's confirmation.")
		return
	}
	syntax.Walk(f, func(n syntax.Node) bool {
		switch n := n.(type) {
		case *syntax.Redirect:
			g.checkRedirect(n)
		case *syntax.CallExpr:
			g.checkCall(words(n.Args), depth)
		}
		return true
	})
}

func (g *guard) checkRedirect(r *syntax.Redirect) {
	switch r.Op {
	case syntax.Hdoc, syntax.DashHdoc, syntax.WordHdoc:
	case syntax.RdrIn:
		g.checkBashPath(word(r.Word), g.cfg.Paths.Reads)
	case syntax.DplIn, syntax.DplOut:
		// Usually a file descriptor (2>&1), but `>& file` redirects to a file.
		if w := word(r.Word); strings.Trim(string(w), "0123456789-") != "" {
			g.checkBashPath(w, g.cfg.Paths.Reads, g.cfg.Paths.Edits)
		}
	case syntax.RdrInOut:
		g.checkBashPath(word(r.Word), g.cfg.Paths.Reads, g.cfg.Paths.Edits)
	default:
		g.checkBashPath(word(r.Word), g.cfg.Paths.Edits)
	}
}

// checkCall checks one simple command and the commands it runs.
func (g *guard) checkCall(args []arg, depth int) {
	for _, a := range args {
		// An argument may be read or written (cat, cp, tee).
		g.checkBashPath(a, g.cfg.Paths.Reads, g.cfg.Paths.Edits)
	}
	for _, c := range g.expand(args) {
		g.checkCommand(c)
		if s, ok := script(c.words()); ok {
			if s.dynamic() {
				g.v.ask("A script only known at run time (`%s`) needs the user's confirmation.", s)
			}
			g.checkScript(string(s), depth+1)
		}
	}
}
