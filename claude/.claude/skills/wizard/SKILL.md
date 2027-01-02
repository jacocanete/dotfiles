---
name: wizard
description: Manual steps only the human can perform, turned into an interactive bash script. Use whenever you are about to hand the user steps to do by hand: third-party dashboards, API keys or OAuth apps, `.env` values, GitHub secrets or variables, provisioning infrastructure, or a one-off migration or cutover.
---

# Wizard

A **wizard** is a bash script that walks a human, step by step, through a manual procedure that's tedious to do by hand and tedious to re-explain to an AI every time. It opens each URL, says exactly what to click and copy, captures the values, writes them where they belong (`.env`, GitHub secrets), confirms at every stage, and shows how many stages are left. It might configure third-party services, run a one-off migration, or move the project from one state to another.

The delightful UX is already solved by [template.sh](template.sh): stage-by-stage progress, confirmation gates, cross-platform URL opening (including WSL), hidden secret entry, idempotent `.env` upserts, `gh secret`/`gh variable` writes, and a closing summary. **Your job is only to scope the procedure and author its stages.** The library above the `STAGES` marker is identical in every wizard; that consistency is the point: never hand-edit it.

A wizard is ephemeral by default: built for one run, saved to a scratch or `scripts/` path, deleted when the job's done. Commit it only when the user wants a repeatable setup path that should live in the repo.

## Process

### 1. Scope the procedure

Work out every manual step the human must take and every value that gets captured along the way. Read the repo first, don't ask cold:

- For setup: `.env`, `.env.example`, `.env.*`, `README`, `docker-compose*`, framework config, and `.github/workflows/*` (every `secrets.*` / `vars.*` reference is a value the wizard must produce).
- For a migration or transition: the current state, the target state, and the irreversible actions between them.

Then show the user the ordered list of stages and the values each produces, and confirm: they may add, drop, or reorder.

**Done when:** every stage is named in order, and for each captured value you know (a) where the human gets it, (b) where it's written (`.env`, a GitHub secret, both, or nowhere; some stages are pure actions), and (c) whether it's secret (hidden entry) or public.

### 2. Map each stage's journey

For each stage, write the precise path a human follows: which URL to open, what to do there, where a value is shown, which variable it fills: e.g. "Dashboard → Developers → API keys → Reveal test key → copy". Where you don't actually know the current UI or the exact command, say so and ask the user or check the docs: never invent steps that may not exist.

**Done when:** every stage traces to concrete instructions a stranger could follow.

### 3. Author the wizard

Copy `template.sh` to the target path. Replace the example stage with one `stage` per step, in dependency order. Use the library helpers: `stage`, `say`/`step`, `open_url`, `ask`/`ask_secret`, `choose` (pick from a list), `spin` (run a slow command behind a spinner), `write_env`, `set_secret`/`set_var`, `pause`/`confirm`, `as_root "Why" command` (every root command), `unlock_sudo "Why"` (ahead of a script that calls sudo itself). Set `TOTAL_STAGES` to the number of stages you wrote.

Hold the bar the template sets: open the URL before asking for its value, use `ask_secret` for anything secret, `write_env` every persisted value, `set_secret` only the values CI actually needs, and `confirm` before any irreversible action. Each `stage` clears the screen so only the current step is visible: keep a stage to one focused task so nothing the human needs scrolls away. Don't touch the library above the marker.

### 4. Verify and hand off

- `bash -n <script>`; run `shellcheck` if available.
- `chmod +x <script>`.
- Trace it statically, since a real run blocks on human input: every value from step 1 is captured and lands where step 1 said, and every `set_secret` name exactly matches a `secrets.*` reference in CI.
- Say in a line or two what it will ask for, then open it on the user's screen yourself with `WIZARD_WAIT=1 bash <script>`, as a background command (`run_in_background` in Claude Code). It opens its own window on Omarchy (desktop, ProBook), or a pane beside yours in the Herdr app on any machine and in Herdr on `home-dev`, where links show up for the user to Ctrl+click. The command ends when the wizard does, which wakes you with the result: end your turn meanwhile, with no polling and no asking the user to report back.
  - If your harness doesn't wake you when a background command ends, leave out `WIZARD_WAIT=1`: the script returns at once, and the user tells you when they are done.
- Act on the `Wizard result:` line and the record under it (stages reached, answers, names written, anything skipped). Secrets show only as `provided` or `empty`; anything typed into `ask` or `choose` is shown to you in full, so take secrets with `ask_secret` only.
  - `finished`: check the result yourself, handle anything skipped, delete an ephemeral wizard, and carry on with the task that needed it.
  - `cancelled`: the user stopped it. Ask what they want changed; don't reopen it unasked.
  - `failed` or `ended early`: find the cause from the last stage recorded, fix the script, and reopen it. Saved values are offered again.
  - `never started`: give the user the command that starts it.
- If it's a repeatable setup path, commit it and link it from the README so the next person runs the script instead of asking an AI.
