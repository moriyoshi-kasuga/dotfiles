// claude-guard is a PreToolUse hook for Claude Code. It reads the hook input on stdin and
// either lets the tool call through (exit 0, no output), asks the user (exit 0 with a
// permissionDecision of "ask", which asks even in auto mode), or blocks it (exit 2, with the
// reason on stderr fed back to Claude).
//
// Usage: claude-guard --config <file>
//
//	claude-guard --check-config --config <file>
package main

import (
	"encoding/json"
	"flag"
	"fmt"
	"io"
	"os"
	"slices"
	"strings"
)

// gitPath is set at build time so that the hook does not depend on the caller's PATH.
var gitPath = "git"

func main() {
	os.Exit(run(os.Args[1:], os.Stdin, os.Stdout, os.Stderr))
}

func run(args []string, stdin io.Reader, stdout, stderr io.Writer) (code int) {
	// A failing guard must not let the tool call through, so every failure blocks.
	defer func() {
		if r := recover(); r != nil {
			code = fail(stderr, fmt.Errorf("%v", r))
		}
	}()

	flags := flag.NewFlagSet("claude-guard", flag.ContinueOnError)
	flags.SetOutput(stderr)
	configPath := flags.String("config", "", "the JSON config")
	checkConfig := flags.Bool("check-config", false, "check the config and exit")
	if err := flags.Parse(args); err != nil {
		return fail(stderr, err)
	}

	cfg, err := loadConfig(*configPath)
	if *checkConfig {
		problems := []string{}
		if err != nil {
			problems = append(problems, err.Error())
		} else {
			problems = cfg.problems()
		}
		for _, p := range problems {
			fmt.Fprintln(stderr, p)
		}
		if len(problems) > 0 {
			return 1
		}
		return 0
	}
	if err != nil {
		return fail(stderr, err)
	}

	input, err := io.ReadAll(stdin)
	if err != nil {
		return fail(stderr, err)
	}
	v, err := check(cfg, input)
	if err != nil {
		return fail(stderr, err)
	}
	return v.write(stdout, stderr)
}

func fail(stderr io.Writer, err error) int {
	fmt.Fprintf(stderr, "BLOCKED: the guard itself failed: %v\n", err)
	return 2
}

// verdict collects the reasons to block or ask. Blocking wins over asking.
type verdict struct {
	blocks, asks []string
}

func (v *verdict) block(format string, a ...any) {
	v.blocks = append(v.blocks, fmt.Sprintf(format, a...))
}

func (v *verdict) ask(format string, a ...any) {
	v.asks = append(v.asks, fmt.Sprintf(format, a...))
}

func (v *verdict) write(stdout, stderr io.Writer) int {
	if len(v.blocks) > 0 {
		fmt.Fprintf(stderr, "BLOCKED: %s\n", strings.Join(uniq(v.blocks), "\n"))
		return 2
	}
	if len(v.asks) > 0 {
		out := map[string]any{"hookSpecificOutput": map[string]any{
			"hookEventName":            "PreToolUse",
			"permissionDecision":       "ask",
			"permissionDecisionReason": strings.Join(uniq(v.asks), "\n"),
		}}
		if err := json.NewEncoder(stdout).Encode(out); err != nil {
			return fail(stderr, err)
		}
	}
	return 0
}

func uniq(s []string) []string {
	s = slices.Clone(s)
	slices.Sort(s)
	return slices.Compact(s)
}
