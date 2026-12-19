package main

import (
	"regexp"
	"strings"
)

// checkGh judges a gh command. Writes go through only for the allowed repositories, and only
// where the repository is spelled out rather than taken from the current directory.
func (g *guard) checkGh(w []arg) {
	switch {
	case matchName(w, 0, []string{"gh", "api"}):
		g.checkGhAPI(w)
	case matchAny(w, g.cfg.ghRepoWrites) != nil:
		g.checkRepoWrite(w, strings.Join(matchAny(w, g.cfg.ghRepoWrites), " "))
	case matchAny(w, g.cfg.ghReads) != nil, matchAny(w, g.cfg.denied) != nil, matchAny(w, g.cfg.asked) != nil:
	default:
		g.v.ask("`gh` commands other than the known read-only ones need the user's confirmation.")
	}
}

// checkRepoWrite needs `-R owner/repo`. Without it the command is blocked, so that Claude adds
// it instead of the user being asked.
func (g *guard) checkRepoWrite(w []arg, name string) {
	g.githubWrite = true
	var repos, urls []arg
	for i, a := range w {
		switch t := string(a); {
		case t == "-R" || t == "--repo":
			if i+1 < len(w) {
				repos = append(repos, w[i+1])
			} else {
				repos = append(repos, "")
			}
		case strings.HasPrefix(t, "--repo="):
			repos = append(repos, arg(strings.TrimPrefix(t, "--repo=")))
		case strings.HasPrefix(t, "-R"):
			repos = append(repos, arg(strings.TrimPrefix(t, "-R")))
		case strings.HasPrefix(t, "http://"), strings.HasPrefix(t, "https://"), strings.HasPrefix(t, "ssh://"), strings.HasPrefix(t, "git@"):
			// A URL argument picks the repository itself (gh pr comment <url>).
			urls = append(urls, a)
		}
	}
	if len(repos) == 0 {
		g.v.block("`%s` must name its repository with a literal `-R owner/repo` instead of relying on the current directory. Write the literal string in every call, even when calling `gh` many times: a variable or command substitution in `-R` cannot be checked and asks the user.", name)
		return
	}
	for _, r := range repos {
		if r.dynamic() {
			g.v.ask("`%s` on `%s` needs the user's confirmation (write `-R owner/repo` as a literal string so that it can be checked).", name, r)
		} else if !g.cfg.repoAllowed(string(r)) {
			g.v.ask("`%s` on `%s` needs the user's confirmation (not an allowed repository).", name, r)
		}
	}
	for _, u := range urls {
		if u.dynamic() || !g.cfg.repoAllowed(urlRepo(string(u))) {
			g.v.ask("`%s` with `%s` needs the user's confirmation (not an allowed repository).", name, u)
		}
	}
}

var urlRepoRe = regexp.MustCompile(`^(https?://|ssh://)?([^@/]+@)?(www\.)?github\.com[:/]([^/]+)/([^/?#]+)`)

// urlRepo returns owner/repo of a github.com URL (https, ssh or scp-like), or "".
func urlRepo(u string) string {
	m := urlRepoRe.FindStringSubmatch(u)
	if m == nil {
		return ""
	}
	return m[4] + "/" + strings.TrimSuffix(m[5], ".git")
}

// gh api flags that take a value.
var ghAPIValueFlags = set("-X", "--method", "-f", "--raw-field", "-F", "--field", "-H", "--header",
	"--input", "-q", "--jq", "-t", "--template", "-p", "--preview", "--hostname", "--cache")

// checkGhAPI lets GET and HEAD requests through. Every write, and graphql, asks.
func (g *guard) checkGhAPI(w []arg) {
	i := 1
	for i < len(w) && w[i] != "api" {
		i++
	}
	method, body := "", false
	var positional []arg
	rest := w[i+1:]
	for j := 0; j < len(rest); j++ {
		t := string(rest[j])
		if t == "--" {
			positional = append(positional, rest[j+1:]...)
			break
		}
		if !strings.HasPrefix(t, "-") || t == "-" {
			positional = append(positional, rest[j])
			continue
		}
		// --name=value, -Xvalue, -X=value, or the value in the next word.
		name, value, inline := t, "", false
		if strings.HasPrefix(t, "--") {
			name, value, inline = strings.Cut(t, "=")
		} else if len(t) > 2 {
			name, value, inline = t[:2], strings.TrimPrefix(t[2:], "="), true
		}
		if !ghAPIValueFlags[name] {
			continue
		}
		if !inline && j+1 < len(rest) {
			j++
			value = string(rest[j])
		}
		switch name {
		case "-X", "--method":
			method = value
		case "-f", "--raw-field", "-F", "--field", "--input":
			body = true
		}
	}

	if len(positional) != 1 {
		g.v.ask("`gh api` with %d endpoints needs the user's confirmation.", len(positional))
		return
	}
	if method == "" && body {
		method = "POST"
	}
	switch m := strings.ToUpper(method); {
	case positional[0] == "graphql":
		g.githubWrite = true
		g.v.ask("`gh api graphql` needs the user's confirmation.")
	case arg(method).dynamic():
		g.v.ask("`gh api` with a method only known at run time needs the user's confirmation.")
	case m != "" && m != "GET" && m != "HEAD":
		g.githubWrite = true
		g.v.ask("`gh api -X %s` needs the user's confirmation.", m)
	}
}
