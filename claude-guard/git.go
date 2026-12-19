package main

import (
	"os/exec"
	"strings"
)

// git options before the subcommand: the ones that take a separate argument, and the ones
// that do not change where git acts.
var (
	gitArgOptions = set("-C", "-c", "--git-dir", "--work-tree", "--namespace", "--config-env")
	gitHarmless   = set("-P", "--no-pager", "-p", "--paginate", "--no-optional-locks", "--no-replace-objects")
)

func (g *guard) checkGit(w []arg) {
	i, moved := 1, false
	for i < len(w) && strings.HasPrefix(string(w[i]), "-") {
		moved = moved || !gitHarmless[string(w[i])]
		if gitArgOptions[string(w[i])] {
			i++
		}
		i++
	}
	if i >= len(w) || w[i] != "push" {
		return
	}
	if moved {
		g.v.ask("`git push` with options before `push` needs the user's confirmation.")
		return
	}
	g.pushes = append(g.pushes, w[i+1:])
}

// checkPush judges the arguments after `git push`. git push cannot name the repository, so its
// remote is resolved in the cwd of the tool call.
func (g *guard) checkPush(args []arg) {
	var remote *arg
	positional, onlyArgs, value := 0, false, false
	for _, a := range args {
		t := string(a)
		if value {
			value = false
			continue
		}
		if !onlyArgs {
			switch {
			case t == "--":
				onlyArgs = true
				continue
			case t == "-o" || t == "--push-option":
				value = true
				continue
			// Redoing a pushed branch (after a rebase) is fine; overwriting others' work is not.
			case strings.HasPrefix(t, "--force-with-lease"), t == "--force-if-includes":
				continue
			case t == "--force", t == "--delete", t == "--mirror", t == "--prune",
				// These can send to another repository or run another program.
				strings.HasPrefix(t, "--repo"), strings.HasPrefix(t, "--receive-pack"), strings.HasPrefix(t, "--exec"):
				g.v.ask("`git push %s` needs the user's confirmation.", a)
				continue
			case strings.HasPrefix(t, "--"):
				continue
			case strings.HasPrefix(t, "-") && len(t) > 1:
				if strings.ContainsAny(t[1:], "fd") {
					g.v.ask("`git push %s` needs the user's confirmation.", a)
				}
				value = strings.HasSuffix(t, "o")
				continue
			}
		}
		if positional == 0 {
			remote = &a
		} else if a.dynamic() || strings.HasPrefix(t, "+") || strings.HasPrefix(t, ":") {
			g.v.ask("`git push` with the refspec `%s` needs the user's confirmation.", a)
		}
		positional++
	}

	switch {
	case remote != nil && remote.dynamic():
		g.v.ask("`git push` to a remote only known at run time needs the user's confirmation.")
		return
	case g.cwd == "":
		g.v.ask("`git push` needs the user's confirmation (unknown directory).")
		return
	}

	var remotes, urls []string
	switch {
	case remote == nil:
		// Which remote a bare push uses depends on config, so every remote must be allowed.
		remotes = g.git("remote")
	case strings.ContainsAny(string(*remote), "/:"):
		urls = []string{string(*remote)}
	default:
		remotes = []string{string(*remote)}
	}
	for _, r := range remotes {
		urls = append(urls, g.git("remote", "get-url", "--push", "--all", r)...)
	}
	if len(urls) == 0 {
		g.v.ask("`git push` needs the user's confirmation (no remote URL found).")
	}
	for _, u := range urls {
		if !g.cfg.repoAllowed(urlRepo(u)) {
			g.v.ask("`git push` to `%s` needs the user's confirmation (not an allowed repository).", u)
		}
	}
}

// git runs git in the cwd of the tool call and returns the words of its output.
func (g *guard) git(args ...string) []string {
	out, err := exec.Command(gitPath, append([]string{"-C", g.cwd}, args...)...).Output()
	if err != nil {
		return nil
	}
	return strings.Fields(string(out))
}
