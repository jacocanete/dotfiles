---
name: ocr-review
description: OpenCodeReview through subagents. OCR picks the files and rules, and one fresh subagent reviews each file group in parallel. Use for every OCR review in Claude Code, of an increment, a commit or a range, and for ocr-simplify's rounds.
---

# OCR review

OCR handles the deterministic part through `ocr delegate`: file selection, exclusions and rules. No LLM endpoint is involved. The review follows how `ocr review` itself works: the files are split into groups, one fresh reviewer takes each group in parallel, and you merge the results.

The reviewers stay independent of the author. Brief each one with the scope and the goal. Leave out your own reasoning about the change.

Inputs:
- Scope args from `AGENTS.md`: none, `--commit <sha>`, or `--from <ref> --to <ref>`.
- Background: the approved goal, if there is one.
- Optional `--rule <path>`.
- Focus: `full` by default. `ocr-simplify` sets its own.

Pass the repository explicitly to every command (`--repo <abs>`, `git -C <abs>`), because the shell's cwd is reset between calls.

## 1. Preview

```bash
ocr delegate preview --repo <abs> --format json [scope args] [--rule <path>]
```

If there are no reviewable files, report the exclusions and stop. Markdown is excluded as `unsupported_ext`.

**Done when:** you have `mode`, the refs (`commit`, or `merge_base` and `to`), `reviewable_files` and `excluded_files`.

## 2. Rules

```bash
ocr delegate rule --repo <abs> --format json [same scope args] [--rule <path>] <every reviewable path>
```

**Done when:** every reviewable path sits in a rule group.

## 3. Group

Use the same thresholds as `ocr review`:
- **Fewer than 4 files:** one group when insertions plus deletions total under 200. Otherwise, one group per file.
- **4 or more files:** group files that belong together, such as the same feature or directory, or a module with its tests, config and callers. Keep each group within one rule group where you can, and to 10 files at most.

**Done when:** every reviewable `(path, status)` is in exactly one group.

## 4. Dispatch

Send one `general-purpose` subagent per group, all in one message. Send at most 8 at a time, and send the next 8 once those return. Prompt each one with:

```
Read /home/jacocanete/.claude/skills/ocr-review/reviewer.md and follow it.
Repo: <absolute path>
Mode: <workspace | commit <sha> | range <merge_base>..<to>>
Scope flags: <none | --commit <sha> | --from <ref> --to <ref>>
Rule file: <the --rule path, or none>
Focus: <full | checklist>
Background: <approved goal, or the commit messages, or none>
Scratch dir: <absolute scratchpad path>
Your files (path, status):
- <path> (<status>)
Other changed files, context only: <paths>
```

**Done when:** every subagent has returned.

## 5. Merge

- **Coverage:** match every previewed `(path, status)` to a coverage entry. If a subagent failed, or returned no JSON, dispatch its group once more. If it fails again, mark its files skipped and record the error.
- **Out-of-group notes:** reviewers list problems they saw in other groups' files after their JSON. Add a note as a finding only when the owning group missed it and the code confirms it.
- **Duplicates:** merge findings that point at the same line or mechanism, and keep the clearer text.
- **Proven wrong:** drop only findings the code proves wrong, because a reviewer may have read context you haven't.

Return the findings to the caller, ordered by severity: the triage and report rules in `AGENTS.md`, or step 2 of `ocr-simplify`. Include this summary:
- `total_files`, `reviewed_files` and `coverage_rate`.
- `skipped_files`, each with its reason.
- The excluded files.

**Done when:** every previewed file is reviewed, or skipped with a reason, and no two findings share a line or mechanism.
