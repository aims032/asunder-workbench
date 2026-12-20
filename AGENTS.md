# Working on Asunder as an agent

This file is for any coding agent working in this repo: Claude Code, Codex, or another.
Codex reads this file on its own. Claude Code reads `CLAUDE.md`, which points here.

**Read `CLAUDE.md` first.** It is the build brief: what Asunder is, how Evan works, the stack,
and the rules that hold across the whole build. Everything in it applies to every agent, not only Claude.
This file adds one thing: how two agents share the repo without stepping on each other.

## The routine in one paragraph

Each piece of work gets its own branch, owned by one agent. That agent opens a pull request (PR) into `dev`.
The other agent reviews it by leaving comments on the PR. Evan reads it and merges it.
Agents talk to each other through the PR, never by editing each other's branches.

## Branches

- **`dev`** is where new work lands. Branch off `dev` and open PRs into `dev`.
- **`main`** is the last good version. Agents don't push to it or open PRs into it. Evan moves `dev` to `main`.
- **`swift`** and **`media-packs`** are not for new work. Leave them alone.
- Name a branch after its owner and its topic: `claude/scope-triggers`, `codex/dial-haptics-fix`.
  The part before the slash says who owns it.
- **One owner per branch.** Don't commit to a branch that starts with the other agent's name.
  If you think it needs a change, say so in a PR comment (see Handoffs).
- Don't force-push a branch once its PR has review comments. Add commits, so the reviewer can see what changed.
- Don't commit straight to `dev`. The only thing that does is the evening changelog task (see `CHANGELOG.md`).

## Before you start

1. Look at the open PRs and the branch list. If the other agent already has a branch on the same files, don't start
   a second one. Leave a comment on their PR, or pick different work.
2. Start from the newest `dev`.
3. Keep the PR small: one change Evan can read in one sitting. He reads every line.

## Opening a PR

- Open it as a **draft** while you are still working. Mark it ready when the checks below pass.
- Fill in the PR template. The "Handoff" part is how the other agent knows what you want from them.
- Run the checks CI runs, and say in the PR which ones you ran:
  - React Native work, from `AsunderRN/`: `npx tsc --noEmit` and `npx jest`
  - Swift core work, from the repo root: `swift test --package-path AsunderCore`
- If a check fails and you can't fix it, say so plainly in the PR. Don't mark it ready.

## Handoffs

A handoff is a PR comment addressed to the other agent. Start it with who it is for, so it is easy to find:

> **For Codex:** please review the wrap math in `Band.ts`. I am unsure about positions exactly at 1.0.

> **For Claude:** review done. Two problems in `Analyzer.ts`, noted inline. Nothing else.

Say what you want (a review, an answer, a follow-up change on their branch), which files, and anything you are unsure of.
The other agent starts with no memory of your session, so the comment has to stand on its own.

## Reviewing the other agent's PR

- Leave comments. Don't push fixes to their branch.
- Point at the line, say what goes wrong, and give an example input that breaks it if you have one.
- Check the change against `CLAUDE.md` and `docs/`: plain names in code, feel numbers in `Tuning.ts`,
  nothing decided that the docs mark **Open**, no story content written by an agent.
- If the two of you disagree, don't settle it between yourselves by trading commits.
  Each of you states your case in one comment, then leave it for Evan.

## What stays with Evan

- Merging. Agents don't merge PRs, their own or each other's.
- Anything the docs mark **Open**, all story content, and all final artwork.
- Moving `dev` to `main`.
