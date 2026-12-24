//! claude-guard is a PreToolUse hook for Claude Code that keeps GitHub writes (gh, git push)
//! to the allowed repositories. It reads the hook input on stdin and lets the Bash command
//! through (exit 0, no output), asks the user (exit 0 with a permissionDecision of "ask",
//! which asks even in auto mode), or blocks it (exit 2, with the reason on stderr fed back to
//! Claude).
//!
//! It guards against mistakes in an ordinary flow, not against an agent that tries to get
//! around it. What the user can judge from the command (a repository that is not allowed, a
//! force push) asks. What hides where the write goes, and can be written so that the guard
//! sees it, blocks, so that Claude rewrites it instead of the user being asked.
//!
//! Usage: claude-guard --config <file>

mod config;
mod gh;
mod git;
mod guard;
mod shell;
#[cfg(test)]
mod tests;
mod vars;

use std::io::Read;
use std::process::ExitCode;

use anyhow::{Context, bail};

fn main() -> ExitCode {
    // Claude Code lets a tool call through when a hook fails with any code but 2, so every
    // failure, panics included, blocks.
    std::panic::set_hook(Box::new(|info| {
        eprintln!("BLOCKED: the guard itself failed: {info}");
        std::process::exit(2);
    }));
    match run() {
        Ok(code) => code,
        Err(e) => {
            eprintln!("BLOCKED: the guard itself failed: {e:#}");
            ExitCode::from(2)
        }
    }
}

fn run() -> anyhow::Result<ExitCode> {
    let args: Vec<String> = std::env::args().skip(1).collect();
    let [flag, path] = args.as_slice() else {
        bail!("usage: claude-guard --config <file>");
    };
    if flag != "--config" {
        bail!("usage: claude-guard --config <file>");
    }
    let cfg = config::Config::load(path)?;
    let mut input = String::new();
    std::io::stdin()
        .read_to_string(&mut input)
        .context("reading the hook input")?;
    let verdict = guard::check(&cfg, &input)?;

    if !verdict.blocks.is_empty() {
        eprintln!("BLOCKED: {}", join(&verdict.blocks));
        return Ok(ExitCode::from(2));
    }
    if !verdict.asks.is_empty() {
        let out = serde_json::json!({"hookSpecificOutput": {
            "hookEventName": "PreToolUse",
            "permissionDecision": "ask",
            "permissionDecisionReason": join(&verdict.asks),
        }});
        println!("{out}");
    }
    Ok(ExitCode::SUCCESS)
}

fn join(reasons: &std::collections::BTreeSet<String>) -> String {
    reasons.iter().cloned().collect::<Vec<_>>().join("\n")
}
