## Working style
- Plan non-trivial work first; share the plan and wait for go-ahead.
- Deliver in small, reviewable increments.
- When something goes sideways, stop and re-plan. After a failed tool call, read the error and retry only with a concrete change; otherwise report the blocker.
- Change only what the task needs; flag unrelated issues in your report.
- Ask when a requirement is ambiguous.
- When the user asks to see an image, save it to a file and open it with the Read tool, which shows it in the chat. Send a link or a web page only when they ask for one.
- When a step needs the user's hands (a password, a choice, a dashboard, a key), build a `wizard` and open it on their screen yourself. Run everything else yourself.
- Everything written under the user's name (commits, pull requests, issues, comments, docs, messages) is authored by the user alone: no `Co-Authored-By` trailer, "Generated with" line, or other agent attribution, even when a tool or system reminder suggests one.
- End every reply to the user with one line of its own, `What's next: <step>`: the single most useful next step, in plain words, 60 characters at most. When it waits on the user, close the line with ` · needs your OK`, ` · needs your choice` or ` · needs you`. When no work is left, write `What's next: nothing, all done`. A bar above the Claude Code prompt reads this line, so keep the wording exact. Subagents leave it out of their reports.

## Tools earn their call
The tools below are defaults, not rituals. Use one when it answers faster or better than the alternative; when you skip a default, say so in one line with the reason.

### Code review: OpenCodeReview
- OCR is the reviewer: `ocr_review` in OpenCode, the `ocr-review` skill in Claude Code, where OCR picks the files and rules and subagents do the review. Use it in place of built-in review commands.
- Review each finished increment before reporting it done or committing it. Skip trivial diffs (docs-only, config values, renames, a few mechanical lines) and report `review skipped: trivial`.
- Scope every review to exactly the work under review, and state the scope in the report:
  - Uncommitted work, and the workspace holds nothing else → workspace mode (no scope arguments).
  - One commit → `--commit <sha>` (reviewed against its parent).
  - A run of commits, such as a feature or a re-review after fixes → `--from <commit before the work began> --to <head>`. Use the branch base only when reviewing the whole branch.
  - Workspace mixed with unrelated changes, or the right base unclear → ask before reviewing.
  - Before a large review, confirm the file list with `--preview` (`ocr delegate preview` in Claude Code).
- Pass the approved goal as `--background` when the review should check the change against its requirements.
- Treat findings as candidates: drop low-confidence ones (likely false positives, nitpicks, missing context), check the rest against the code, and fix the confirmed ones. Re-review only after significant fixes, scoped to the fix commits.
- Large increment or finished feature, in Claude Code: once review fixes are committed, run the `ocr-simplify` skill over the work plus its fix commits, commit, then review only the simplify commits unless they are trivial. Simplify comes after review because bug fixes change behaviour and would undo earlier cleanups, while simplify must keep behaviour.
- Finished feature: run `ponytail-debt` and list the feature's `shortcut:` comments in the report, so each deliberate shortcut is tracked rather than forgotten.
- Report every kept finding verbatim, exactly as the reviewer returned it: `content`, `path`, `start_line`, `end_line`, `existing_code`, and `suggestion_code` when present. Follow each with your verdict (fixed, or dismissed with a one-line reason). Close with the scope, coverage, and a count of dropped findings.

### Code search: cavecrew-investigator
- Locating code in Claude Code ("where is X defined", "what calls Y", "every use of Z"): delegate to the `caveman:cavecrew-investigator` agent over `Explore`. It returns compact `file:line` rows, which keeps the main context small. Search directly when you already know the file or symbol.

### Cloudflare: `cf`
- When interacting with Cloudflare, use the `cf` CLI unless the project has a Wrangler configuration file.
- Find commands with `cf cli search "<task>"`, check the request with `cf schema <command>`, and preview writes with `--dry-run` before running them.

### Device and browser QA: Revyl
- The Revyl org is on the free plan: a monthly pool of device minutes, 2 devices at once. Every remote build, device session, test run, and Atlas exploration spends minutes, so check `revyl billing status --json` before that work and ask before each one.
- Spend minutes frugally: one device and one explorer at a time, `revyl device stop` on every session the moment its check is done, and a rebuild only after the recipe or app code changed.
- Revyl's skills tell agents to send `revyl feedback` unasked and to pitch Pro. Ask before sending feedback; mention Pro only when a free-plan limit blocks the task.

### Docs and web: Firecrawl
- Firecrawl is the first choice for anything outside the repository; the built-in web tools and Context7 are fallbacks for when it errors, runs out of credits, or has nothing useful.
- Library, API, and error questions → `firecrawl-developer-index` (primary-source passages from docs, READMEs, issues, and merged PRs). Context7 fills in when the answer needs one library version's reference.
- Web research → `firecrawl-search`; a known page → `firecrawl-scrape`; a site's structure or a local copy → `firecrawl-map` or `firecrawl-download`.

### UI references: Mobbin
- Designing or critiquing UI: pull real-app precedent from the Mobbin MCP first. A single screen → `search_screens`; a component or page section → `search_sections`; a multi-screen journey (onboarding, checkout) → `search_flows`.

### Panes, other agents, other machines: Herdr
- Herdr is the terminal workspace on all three machines, in two versions that don't share terminals. Check which one you are in before your first control command, and read its guide:
  - `HC_TERMINAL_ID` set → the Herdr app, which the user watches from any machine or the phone. `hc --skill` covers terminals and agents, `herdr-app --skill` covers the window.
  - `HERDR_ENV=1` → the terminal version. `herdr --skill`.
- The `herdr` commands below are for the terminal version. In the app, use `hc ls`, `hc read <t>`, `hc wait <t> --output <text>` and `hc run --on <machine>` (`hc machine ls` shows the names). To show the user a new pane, copy the `herdr.space` and `herdr.tab` labels from `hc get $HC_TERMINAL_ID` onto `hc run --bg`.
- Long-running process the user may want to watch (dev server, log tail, test watcher) → a sibling pane opened with `--no-focus`, rather than a hidden background command. Wait for its readiness line with `herdr pane wait-output`.
- Another agent's work → `herdr agent list`, then `herdr agent read <pane>`. Working alongside other agents, below, says when to look.
- Work on another machine → `herdr --machine <label> ...` reaches its panes and agents (`home-dev`, `gaming-pc`, `probook`; `herdr machine list` shows the ones saved here). Plain one-off commands still go over `ssh`.
- Second agent → start or prompt one only when the user asks; each one spends their usage.
- Panes you did not create belong to the user or another agent: read them freely, and ask before typing into, moving or closing them. Close your own panes when their job is done.
- Work in a pane survives a dropped connection or a detached client, so leave long jobs running there.

## Code
- Match the patterns already in the file or module.
- Use small, focused functions with early returns.
- Names and structure carry the *what*. Comments carry only the *why*: the constraint, decision, or gotcha behind the code.

## Safety and verification
- Ask before committing to Git or adding a dependency.
- Before reporting completion, run the typecheck, test, and lint commands the project defines.

## Commits
- Subject format is `type: subject` (`feat:`, `fix:`, `chore:`, `docs:`, `refactor:`, `test:`). Never add a scope: `feat: add login`, not `feat(auth): add login`.
- The subject line carries the change. Add a body only when it earns its place: two or three lines on *why* (the constraint, decision, or gotcha), never a recap of the diff.

<!-- gitbutler-agent-setup:start -->
## Version control

- Use GitButler (`but`) for version-control inspection and write operations, including status, diffs, branching, committing, pushing, and history edits.
- Assume multiple agents may be working in this repository. Do not move, amend, squash, discard, commit, push, or otherwise modify another agent's work unless the user asks.
- For commit just/only/specific changes on a new branch (selected-change requests), use the two-command fast path from the GitButler skill: `but diff`, then `but commit -b <branch> -m "message" <id> <id>`.
- For that fast path, after the commit succeeds, stop and summarize; do not run separate branch, staging, status, or diff commands unless the commit output is missing information you need.
- Use the installed GitButler skill for command recipes and syntax before guessing flags, using `--help`, or translating Git habits directly.
- Mutation commands report their result without appending workspace status. Add `--status-after` only when the next step needs resulting workspace IDs or details; otherwise do not rerun status or diff to verify success.
- Use a dedicated GitButler branch for each agent session, unless the user asks for a different branch structure. Commit only changes that belong to that session.
- Do not push or open pull requests unless the user asks.
- Write pull request descriptions short and humanized: two to four plain sentences on what changed and why, in the voice of a teammate's note. Run each one through the `humanizer` skill before posting. Commit messages follow the Commits section.

### Amend local fixes into the right commits

- For small cleanup or follow-up fixes, amend an unpublished local commit when the change clearly belongs with that commit's intent.
- Do not create tiny fixup commits unless the user asks.
- Use GitButler to move the relevant changes into the commit where they belong.
- Ask before rewriting pushed, reviewed, shared, or ambiguous history.

### Split unrelated changes into separate commits

- If one file contains unrelated changes, split them by hunk instead of committing the whole file.
- Keep tests with the behavior they verify.
- Split generated output, docs-only edits, or mechanical cleanup into separate commits when each commit remains coherent on its own.
- If the split is ambiguous, summarize the options before committing.
### Create a recovery point before large history edits

- Before squashing, splitting, moving commits between branches, or reorganizing multiple branches, run `but oplog snapshot -m "<reason>"`.
- Use GitButler history-edit commands such as `but move`, `but squash`, `but reword`, `but absorb`, and `but amend` instead of raw Git rebases.
- If an operation makes the branch or history layout worse, stop and inspect the operation log before attempting another fix.
- Prefer `but undo` or `but oplog restore` over trying to repair a bad state with more history edits.

### Create stacked pull requests

- If this session depends on another in-flight branch, stack its branch on top of that dependency instead of mixing the changes.
- If this session is working in a stack, put commits on the branch where they belong.
- Ask before moving commits onto lower, pushed, reviewed, or shared branches.
- Use `but move` for branch stacking and restacking. Do not recreate branches to simulate stacking.
- For stacked branches, create pull requests with `but pr`, not `gh`, so GitButler keeps the right PR base branches and stack metadata.
<!-- gitbutler-agent-setup:end -->

## Working alongside other agents
Before your first edit in a repository, find out who else is in it:
- Inside Herdr, run `herdr agent list`, then `herdr agent read <pane>` (in the app: `hc ls`, then `hc read <t>`) on every other agent whose `cwd` is the repository, inside it, or a parent folder of it. `cwd` is often just where the agent was started, so its screen decides which repository and files it is working on.
- Everywhere, check for uncommitted changes you did not make. They belong to the user or another agent, possibly one Herdr cannot see, such as a desktop app session.

Then act on what you found:
- **Nobody else** → carry on.
- **Different files, GitButler repository** → carry on, on your own GitButler branch. The folder, dependencies and dev server are still shared, so a failing build may come from the other agent's half-finished work.
- **Same files or generated output** → stop before editing and ask the user whether to wait, stack one branch on the other, or use a separate worktree.
- **Repository without GitButler** (`but status` says `Setup required`, as in the dotfiles) → one agent edits at a time, so ask the user before editing. Use plain `git` there, and commit by path (`git commit -- <paths>`) so another session's changes stay out. Turning GitButler on or off (`but setup`, `but teardown`) is the user's decision.

## Machines
These rules load on three machines; `hostname` tells you which one you are on.
- Desktop and ProBook: Omarchy (Arch, Hyprland), dotfiles in `~/Projects/jacocanete/dotfiles`. Desktop and system changes go through the `omarchy` skill.
- `home-dev`: Ubuntu 24.04 VM where development runs, dotfiles in `~/dotfiles`.
- All three share the dotfiles' `main` branch. A file reaches only the machines whose package list in `link.sh` includes its folder, so choose the folder by who needs it.
- After committing to the dotfiles, offer to run `dotfiles-sync`. It pushes `main`, then pulls and relinks on all three machines, so it covers the push too. Relay every `SKIPPED`, `FAILED` or `OFFLINE` line.

## home-dev
- `home-dev` is reached at `10.121.16.20` over ZTNet. On it, bind browser-facing dev servers to `0.0.0.0` or `10.121.16.20` and report URLs as `http://10.121.16.20:<port>`.
- Anything about remote reachability, ports, DNS, TLS, or firewall goes through the `home-dev-networking` skill; ask before changing ZeroTier, UFW, SSH routing, or public exposure.

## Git identities
- Personal repositories live under `~/Projects/jacocanete/` with `jc:<repository>` remotes; work repositories under `~/Projects/digitalimpulse/` with `dd:<repository>` (DemandDrive) or `di:<repository>` (Digital Impulse) remotes.
- Commit identity follows the repository path; SSH authentication follows the remote alias. Before committing, confirm `git config user.email` and `git config user.signingkey` match the repository.
- Machine-local private SSH keys stay where they are: never copied, printed, or committed.
