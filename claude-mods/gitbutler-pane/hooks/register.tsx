import { atom, read, update } from 'claude-code'
import type { EngineInterface, Register } from 'claude-code'

import type {
  GbBranch,
  GbCommit,
  GbCount,
  GbDiff,
  GbFile,
  GbSnapshot,
  GbStack,
} from '../types'

const PANE = 'gitbutler'
const TITLE = 'GitButler'
// A tree draws 100,000 characters at most; keep the diff well under it.
const DIFF_LIMIT = 60_000
const MAX_ROWS = 400
const NOT_WORKSPACE = 'Not a GitButler workspace'

// Shape tags decline what an earlier version stored, which outlives a reload.
const folder = atom({ plugin: 'gitbutler-pane', key: 'folder' } as const, '')
const snapshot = atom(
  { plugin: 'gitbutler-pane', key: 'snapshot' } as const,
  null,
  { shape: 'snapshot-2' },
)
const diff = atom({ plugin: 'gitbutler-pane', key: 'diff' } as const, null, {
  shape: 'diff-1',
})
const expanded = atom(
  { plugin: 'gitbutler-pane', key: 'expanded' } as const,
  [],
  { shape: 'expanded-1' },
)
// Session-scoped, not a module variable: a reload or a lost hooks worker re-runs
// session.start, and must not reopen a pane the person closed. The band reopens it.
const autoOpened = atom({ plugin: 'gitbutler-pane', key: 'autoOpened' } as const, false)
const commitCounts = atom(
  { plugin: 'gitbutler-pane', key: 'commitCounts' } as const,
  {},
  { shape: 'commit-counts-1' },
)

const STATUS_LABEL: Record<string, string> = {
  completelyUnpushed: 'local',
  nothingToPush: 'pushed',
  unpushedCommits: 'unpushed commits',
  unpushedCommitsRequiringForce: 'needs force push',
}
const CHANGE_LETTER: Record<string, string> = {
  added: 'A',
  modified: 'M',
  removed: 'D',
  deleted: 'D',
  renamed: 'R',
}
const LETTER_COLOR: Record<string, string> = {
  A: 'success',
  M: 'warning',
  D: 'error',
  R: 'suggestion',
}
// The dimmed tints: the full ones are glaring as whole-row fills on the desktop app.
const ROW_BACKGROUND: Record<string, string> = { add: 'diffAddedDimmed', del: 'diffRemovedDimmed' }

type Json = Record<string, unknown>
type Ran = { json: unknown; error?: undefined } | { error: string; json?: undefined }
type DiffRow = { kind: 'hunk' | 'add' | 'del' | 'ctx'; num: string; text: string }

const isRecord = (value: unknown): value is Json =>
  typeof value === 'object' && value !== null && !Array.isArray(value)
const str = (value: unknown): string => (typeof value === 'string' ? value : '')
const list = (value: unknown): unknown[] => (Array.isArray(value) ? value : [])
const firstLine = (text: string): string => text.trim().split('\n')[0]?.trim() ?? ''
const baseName = (path: string): string => path.split('/').filter(Boolean).pop() ?? path
const grouped = (n: number): string => String(n).replace(/\B(?=(\d{3})+(?!\d))/g, ',')
const plural = (n: number, word: string): string => `${n} ${word}${n === 1 ? '' : 's'}`

function parseJson(text: string): unknown {
  try {
    return JSON.parse(text)
  } catch {
    return undefined
  }
}

async function runBut($: EngineInterface, cwd: string, args: string[]): Promise<Ran> {
  let ran
  try {
    ran = await $.process.run(['but', ...args, '--json'], { cwd, timeoutMs: 15_000 })
  } catch (err) {
    const why = err instanceof Error ? err.message : String(err)
    return { error: `Can't run \`but\` (${why}). Is the GitButler CLI on the app's PATH?` }
  }
  const json = parseJson(ran.stdout)
  if (ran.exitCode === 0 && json !== undefined) return { json }
  // A plain repo answers setup_required as JSON; a folder outside git, plain text.
  const isNotGit = /No git repository found/.test(`${ran.stderr}\n${ran.stdout}`)
  if ((isRecord(json) && json.error === 'setup_required') || isNotGit) {
    return { error: `${NOT_WORKSPACE}: ${cwd}` }
  }
  const why =
    (isRecord(json) && str(json.message)) ||
    firstLine(ran.stderr || ran.stdout) ||
    `exit ${ran.exitCode}`
  return { error: `\`but ${args[0]}\` failed: ${why}` }
}

function toFiles(raw: unknown, keyPrefix: string): GbFile[] {
  return list(raw).flatMap(one => {
    if (!isRecord(one) || typeof one.filePath !== 'string') return []
    return [
      {
        key: keyPrefix + one.filePath,
        id: str(one.cliId),
        path: one.filePath,
        change: str(one.changeType),
      },
    ]
  })
}

function toCommit(raw: Json): GbCommit {
  const sha = str(raw.commitId)
  return {
    sha,
    message: firstLine(str(raw.message)),
    isConflicted: raw.conflicted === true,
    files: toFiles(raw.changes, `c:${sha}:`),
  }
}

const toBranch = (raw: Json): GbBranch => ({
  name: str(raw.name),
  status: str(raw.branchStatus),
  upstreamCount: list(raw.upstreamCommits).length,
  commits: list(raw.commits).filter(isRecord).map(toCommit),
})

function toStack(raw: Json): GbStack {
  const branches = list(raw.branches).filter(isRecord).map(toBranch)
  return {
    // Keyed by the stack's top branch: one path's hunks can be unassigned and assigned at once.
    assigned: toFiles(raw.assignedChanges, `s:${branches[0]?.name ?? ''}:`),
    branches,
  }
}

const failed = (where: string, error: string): GbSnapshot => ({
  folder: where,
  error,
  unassigned: [],
  stacks: [],
  base: '',
  behind: 0,
  counts: {},
})

function parseStatus(json: unknown, where: string): GbSnapshot {
  if (!isRecord(json) || !Array.isArray(json.stacks)) {
    return failed(where, "Couldn't read `but status` output.")
  }
  const upstream = isRecord(json.upstreamState) ? json.upstreamState : {}
  return {
    folder: where,
    unassigned: toFiles(json.uncommittedChanges, 'u:'),
    stacks: json.stacks.filter(isRecord).map(toStack),
    base: isRecord(json.mergeBase) ? str(json.mergeBase.commitId).slice(0, 7) : '',
    behind: typeof upstream.behind === 'number' ? upstream.behind : 0,
    counts: {},
  }
}

const NON_TEXT_NOTE: Record<string, string> = {
  binary: 'Binary file: no text diff.',
  tooLarge: 'Too large to show.',
}

function parseDiff(json: unknown, path: string): Pick<GbDiff, 'text' | 'note'> {
  if (!isRecord(json) || !Array.isArray(json.changes)) {
    return { note: "Couldn't read `but diff` output." }
  }
  // A CLI id gone stale since the last refresh can name another file or a whole commit.
  const changes = json.changes.filter(isRecord).filter(change => change.path === path)
  if (changes.length === 0 && json.changes.length > 0) {
    return { note: 'The workspace changed since the last refresh: press Refresh.' }
  }
  let text = ''
  const notes: string[] = []
  for (const { diff: body } of changes) {
    if (!isRecord(body)) continue
    if (body.type !== 'patch') {
      notes.push(NON_TEXT_NOTE[str(body.type)] ?? `No text diff (${str(body.type) || 'unknown'}).`)
      continue
    }
    for (const hunk of list(body.hunks)) {
      const part = isRecord(hunk) ? str(hunk.diff) : ''
      if (part) text += part.endsWith('\n') ? part : `${part}\n`
    }
  }
  if (text.length > DIFF_LIMIT) {
    text = text.slice(0, text.lastIndexOf('\n', DIFF_LIMIT) + 1)
    notes.push('Too large to show whole: cut.')
  }
  if (!text && notes.length === 0) notes.push('No changes.')
  return {
    ...(text && { text }),
    ...(notes.length > 0 && { note: notes.join(' ') }),
  }
}

/** One row per diff line, numbered as the native diff is: new lines, removed by their old number. */
function diffRows(text: string): DiffRow[] {
  const rows: DiffRow[] = []
  let oldNo = 0
  let newNo = 0
  for (const line of text.split('\n')) {
    const head = /^@@ -(\d+)(?:,\d+)? \+(\d+)/.exec(line)
    if (head) {
      oldNo = Number(head[1])
      newNo = Number(head[2])
      rows.push({ kind: 'hunk', num: '', text: line })
    } else if (line.startsWith('+')) {
      rows.push({ kind: 'add', num: String(newNo++), text: line.slice(1) })
    } else if (line.startsWith('-')) {
      rows.push({ kind: 'del', num: String(oldNo++), text: line.slice(1) })
    } else if (line.startsWith(' ')) {
      rows.push({ kind: 'ctx', num: String(newNo), text: line.slice(1) })
      oldNo += 1
      newNo += 1
    }
  }
  return rows
}

const uncommittedFiles = (shot: GbSnapshot): GbFile[] => [
  ...shot.unassigned,
  ...shot.stacks.flatMap(stack => stack.assigned),
]

const allFiles = (shot: GbSnapshot): GbFile[] => [
  ...uncommittedFiles(shot),
  ...shot.stacks.flatMap(stack =>
    stack.branches.flatMap(branch => branch.commits.flatMap(commit => commit.files)),
  ),
]

// Diffs that a refresh or a commit load already fetched, so opening a file draws
// once and runs no `but`. Kept in the module, so a reload empties it.
// shortcut: cached by path, so a file split between unassigned and a stack shows
// all its hunks under either row; per-row hunks need but's hunk assignments.
const diffCache = new Map<string, Pick<GbDiff, 'text' | 'note'>>()
const cacheKey = (file: GbFile): string =>
  file.key.startsWith('c:') ? file.key : `uncommitted:${file.path}`

// Caches a `but diff` answer's files and returns their line counts, in one pass by
// path: parseDiff on the whole list per path is quadratic in files.
// shortcut: counts are per path, so a file split between unassigned and a stack
// shows its whole count in both rows; per-hunk counts need hunk assignments from but.
function fillCache(json: unknown, prefix: string): Record<string, GbCount> {
  const counts: Record<string, GbCount> = {}
  const byPath = new Map<string, unknown[]>()
  for (const change of list(isRecord(json) ? json.changes : undefined)) {
    if (!isRecord(change) || typeof change.path !== 'string') continue
    const group = byPath.get(change.path)
    if (group) group.push(change)
    else byPath.set(change.path, [change])
    if (!isRecord(change.diff)) continue
    const count = (counts[change.path] ??= { added: 0, removed: 0 })
    for (const hunk of list(change.diff.hunks)) {
      for (const line of (isRecord(hunk) ? str(hunk.diff) : '').split('\n').slice(1)) {
        if (line.startsWith('+')) count.added += 1
        else if (line.startsWith('-')) count.removed += 1
      }
    }
  }
  for (const [path, changes] of byPath) diffCache.set(prefix + path, parseDiff({ changes }, path))
  return counts
}

function glance(shot: GbSnapshot): string {
  if (shot.error) return 'GitButler · error'
  const stacks = plural(shot.stacks.length, 'stack')
  return `GitButler · ${baseName(shot.folder)} · ${stacks} · ${uncommittedFiles(shot).length} uncommitted`
}

async function loadDiff($: EngineInterface, file: GbFile): Promise<void> {
  let body = diffCache.get(cacheKey(file))
  if (!body) {
    const ran = file.id
      ? await runBut($, await read($, folder), ['diff', file.id])
      : { error: 'GitButler gave this file no id.' }
    body = ran.error === undefined ? parseDiff(ran.json, file.path) : { note: ran.error }
  }
  // Another file may have been opened while this one loaded; an unchanged diff needs no redraw.
  const open = await read($, diff)
  if (open?.key !== file.key || (open.text === body.text && open.note === body.note)) return
  const shown = body
  await update($, diff, now => (now?.key === file.key ? { key: file.key, ...shown } : now))
}

async function toggleDiff($: EngineInterface, file: GbFile): Promise<void> {
  const cached = diffCache.get(cacheKey(file))
  const shown = await update($, diff, open =>
    open?.key === file.key ? null : { key: file.key, ...(cached ?? { note: 'Loading…' }) },
  )
  if (shown && !cached) await loadDiff($, file)
}

async function toggleCommit($: EngineInterface, commit: GbCommit): Promise<void> {
  const shas = await update($, expanded, open =>
    open.includes(commit.sha) ? open.filter(one => one !== commit.sha) : [...open, commit.sha],
  )
  if (!shas.includes(commit.sha) || !commit.sha) return
  // Counts outlive a reload; the module's diff cache does not.
  const isCached = commit.files.every(file => diffCache.has(cacheKey(file)))
  if ((await read($, commitCounts))[commit.sha] && isCached) return
  // The full sha: a CLI id that never moves, so what is cached under it stays true.
  const ran = await runBut($, await read($, folder), ['diff', commit.sha])
  if (ran.error !== undefined) return
  const counts = fillCache(ran.json, `c:${commit.sha}:`)
  await update($, commitCounts, known => ({ ...known, [commit.sha]: counts }))
}

async function refresh($: EngineInterface): Promise<void> {
  const where = await read($, folder)
  if (!where) return
  const ran = await runBut($, where, ['status', '-f'])
  const shot = ran.error === undefined ? parseStatus(ran.json, where) : failed(where, ran.error)
  const hasUncommitted = uncommittedFiles(shot).length > 0
  const all = hasUncommitted ? await runBut($, where, ['diff']) : undefined
  // A /gitbutler-pane to another folder may have landed while this ran.
  if ((await read($, folder)) !== where) return
  for (const key of diffCache.keys()) if (key.startsWith('uncommitted:')) diffCache.delete(key)
  shot.counts = fillCache(all?.json, 'uncommitted:')
  // Every turn refreshes: redraw only when something changed.
  if (JSON.stringify(await read($, snapshot)) !== JSON.stringify(shot)) {
    await update($, snapshot, () => shot)
  }
  // CLI ids can change between runs: find the open file again by its key.
  const open = await read($, diff)
  if (!open) return
  const file = allFiles(shot).find(one => one.key === open.key)
  if (file) await loadDiff($, file)
  else await update($, diff, () => null)
}

async function resolveFolder($: EngineInterface, arg: string): Promise<string> {
  if (arg.startsWith('/')) return arg
  if (arg === '~' || arg.startsWith('~/')) {
    return `${(await $.env.get('HOME')) ?? ''}${arg.slice(1)}`
  }
  const cwd = await $.session.cwd()
  if (!arg) return (await read($, folder)) || cwd
  return `${cwd}/${arg}`
}

// Open unasked only where it docks as a sidebar, and only for a workspace. The
// desktop app hosts the session headless and attaches after start, so read the roster.
// Any open counts, asked or not: after it, only the person reopens the pane.
async function openPane($: EngineInterface) {
  await update($, autoOpened, () => true)
  return $.ui.open({ id: PANE, title: TITLE })
}

// Once per session: a desktop that attaches again must not reopen a pane the person closed.
async function autoOpen($: EngineInterface): Promise<void> {
  if (await read($, autoOpened)) return
  const shot = await read($, snapshot)
  if (!shot || shot.error) return
  if (!(await $.session.surfaces()).includes('desktop')) return
  const placed = await openPane($)
  if (!placed.isPlaced) $.ui.log(`gitbutler-pane: pane not placed: ${placed.reason}`, { to: 'debug' })
}

export const register: Register = on => {
  on('session.start', async ($, e, next) => {
    if (!(await read($, folder))) await update($, folder, () => e.cwd)
    // Off the start dispatch: the first prompt waits for session.start. Set up
    // before registering, so a refused command name still leaves the pane working.
    $.clock.after(0, () => {
      refresh($)
        .then(() => autoOpen($))
        .catch(error => $.ui.log(`gitbutler-pane: ${error instanceof Error ? error.message : String(error)}`))
    })
    // Not /gitbutler: that name is the user's GitButler skill.
    await $.command.register({
      name: 'gitbutler-pane',
      description: "Show a GitButler workspace's stacks, branches and changes in a pane",
      argumentHint: '[path]',
    })
    return next(e)
  })

  on('session.attach', { surface: 'desktop' }, async ($, e, next) => {
    const joined = await next(e)
    await autoOpen($)
    return joined
  })

  on('command.run', { command: 'gitbutler-pane' }, async ($, e) => {
    const where = await resolveFolder($, e.args.trim())
    // A file passes an exists check, and `but` can't run in it.
    const kind = await $.fs.stat(where).then(stat => stat.kind, () => undefined)
    if (kind !== 'dir') return { text: `No such folder: ${where}` }
    await update($, folder, () => where)
    await update($, diff, () => null)
    await refresh($)
    const placed = await openPane($)
    const shot = await read($, snapshot)
    const notPlaced = placed.isPlaced ? '' : ` (pane not placed: ${placed.reason})`
    return { text: `${shot?.error ?? `GitButler pane: ${where}`}${notPlaced}` }
  })

  on('turn.complete', async ($, e, next) => {
    const done = await next(e)
    const shot = await read($, snapshot)
    // Main-loop turns only; stop only once the folder proved not to be a workspace.
    if (e.agentId === undefined && shot && !shot.error?.startsWith(NOT_WORKSPACE)) {
      await refresh($)
    }
    return done
  })

  // One click to the pane in any workspace session, terminal or desktop. Pressing
  // it while the pane is open only retitles it.
  on('ui.render', { component: 'AbovePrompt' }, async ($, e, next) => {
    const shot = await read($, snapshot)
    if (e.props.hasSurvey || !shot || shot.error) return next(e)
    const { Box, Button, Text } = $.ui.resolve(e)
    return (
      <Box gap={1}>
        <Text dimColor wrap="truncate-end">
          {glance(shot)}
        </Text>
        <Button key="open-pane" label="Open" onPress={() => openPane($)} />
      </Box>
    )
  })

  on('ui.render', { component: 'Pane', requestId: PANE }, async ($, e) => {
    const { Box, Text, Button } = $.ui.resolve(e)
    const [shot, open, openCommits, knownCounts] = await Promise.all([
      read($, snapshot),
      read($, diff),
      read($, expanded),
      read($, commitCounts),
    ])

    if (!shot) return <Text dimColor>Run /gitbutler-pane [path] to load a workspace.</Text>

    if (e.props.placement === 'widget') return <Text>{glance(shot)}</Text>

    const counts = (count: GbCount | undefined) =>
      count && (
        <Text tabular>
          {count.added > 0 && <Text color="success"> +{grouped(count.added)}</Text>}
          {count.removed > 0 && <Text color="error"> −{grouped(count.removed)}</Text>}
        </Text>
      )

    const diffView = (shown: GbDiff) => {
      const rows = shown.text ? diffRows(shown.text) : []
      const visible = rows.slice(0, MAX_ROWS)
      const gutter = Math.max(1, ...visible.map(row => row.num.length)) + 2
      return (
        <Box flexDirection="column" marginBottom={1}>
          {visible.map(row =>
            row.kind === 'hunk' ? (
              <Box paddingLeft={gutter}>
                <Text mono dimColor size="footnote" wrap="truncate-end">
                  {row.text}
                </Text>
              </Box>
            ) : (
              <Box flexDirection="row" backgroundColor={ROW_BACKGROUND[row.kind]}>
                <Box width={gutter} flexShrink={0} paddingRight={1} justifyContent="flex-end">
                  <Text mono dimColor>
                    {row.num}
                  </Text>
                </Box>
                <Text mono>{row.text || ' '}</Text>
              </Box>
            ),
          )}
          {rows.length > MAX_ROWS && (
            <Text dimColor>  {grouped(rows.length - MAX_ROWS)} more lines not shown.</Text>
          )}
          {shown.note && <Text dimColor>  {shown.note}</Text>}
        </Box>
      )
    }

    const fileRows = (files: GbFile[], countByPath: Record<string, GbCount> | undefined) =>
      files.map(file => {
        const letter = CHANGE_LETTER[file.change] ?? '?'
        const color = LETTER_COLOR[letter] ?? 'subtle'
        const cut = file.path.lastIndexOf('/') + 1
        const isOpen = open?.key === file.key
        return (
          <Box flexDirection="column">
            <Button key={file.key} plain onPress={() => toggleDiff($, file)}>
              <Box flexDirection="row" justifyContent="space-between" gap={2} paddingX={1}>
                <Text wrap="truncate-start">
                  <Text dimColor>{isOpen ? '⌄' : '›'}  </Text>
                  <Text dimColor>{file.path.slice(0, cut)}</Text>
                  <Text color={color}>{file.path.slice(cut)}</Text>
                </Text>
                <Text>
                  <Text color={color}>{letter}</Text>
                  {counts(countByPath?.[file.path])}
                </Text>
              </Box>
            </Button>
            {isOpen && diffView(open)}
          </Box>
        )
      })

    const sectionHead = (title: string, count: number) => (
      <Box flexDirection="row" justifyContent="space-between" paddingX={1} marginTop={1}>
        <Text size="footnote" weight="semibold" dimColor>
          {title}
        </Text>
        <Text size="footnote" dimColor>
          {count}
        </Text>
      </Box>
    )

    const commitRows = (commits: GbCommit[]) =>
      commits.map(commit => {
        const isOpen = openCommits.includes(commit.sha)
        const known = knownCounts[commit.sha]
        return (
          <Box flexDirection="column">
            <Button key={`commit:${commit.sha}`} plain onPress={() => toggleCommit($, commit)}>
              <Box flexDirection="row" justifyContent="space-between" gap={2} paddingX={1}>
                <Text wrap="truncate-end">
                  <Text dimColor>{isOpen ? '⌄' : '›'}  </Text>
                  <Text mono dimColor>
                    {commit.sha.slice(0, 7)}
                  </Text>{' '}
                  {commit.message}
                  {commit.isConflicted && <Text color="error"> · conflicted</Text>}
                </Text>
                <Text dimColor>{plural(commit.files.length, 'file')}</Text>
              </Box>
            </Button>
            {isOpen && (
              <Box flexDirection="column" paddingLeft={2}>
                {fileRows(commit.files, known)}
              </Box>
            )}
          </Box>
        )
      })

    const branchBlock = (stack: GbStack, branch: GbBranch, index: number) => (
      <Box flexDirection="column">
        <Box flexDirection="row" justifyContent="space-between" paddingX={1} marginTop={1}>
          <Text>
            <Text weight="semibold">{branch.name}</Text>
            <Text dimColor>  {STATUS_LABEL[branch.status] ?? branch.status}</Text>
          </Text>
          <Text dimColor>
            {branch.upstreamCount > 0 && <Text color="warning">{branch.upstreamCount} upstream · </Text>}
            {plural(branch.commits.length, 'commit')}
          </Text>
        </Box>
        {/* Assigned changes belong to the stack: show them under its top branch. */}
        {index === 0 && stack.assigned.length > 0 && (
          <Box flexDirection="column">
            {sectionHead('Assigned changes', stack.assigned.length)}
            {fileRows(stack.assigned, shot.counts)}
          </Box>
        )}
        {branch.commits.length === 0 && (
          <Box paddingX={1}>
            <Text dimColor>No commits yet.</Text>
          </Box>
        )}
        {commitRows(branch.commits)}
      </Box>
    )

    return (
      <Box flexDirection="column">
        <Box flexDirection="row" justifyContent="space-between" gap={2} paddingX={1}>
          <Text wrap="truncate-end">
            <Text weight="semibold">{baseName(shot.folder)}</Text>
            {!shot.error && (
              <Text dimColor>
                {'  →  '}base {shot.base || '?'}
                {shot.behind > 0 ? ` · ${shot.behind} behind upstream` : ''}
              </Text>
            )}
          </Text>
          <Button key="refresh" plain label="↻ Refresh" onPress={() => refresh($)} />
        </Box>
        {shot.error ? (
          <Box paddingX={1} marginTop={1}>
            <Text color="error">{shot.error}</Text>
          </Box>
        ) : (
          <Box flexDirection="column" overflowY="scroll">
            {shot.unassigned.length === 0 && shot.stacks.length === 0 && (
              <Box paddingX={1} marginTop={1}>
                <Text dimColor>No applied branches and no uncommitted changes.</Text>
              </Box>
            )}
            {shot.unassigned.length > 0 && sectionHead('Unassigned changes', shot.unassigned.length)}
            {fileRows(shot.unassigned, shot.counts)}
            {shot.stacks.map(stack => (
              <Box flexDirection="column">
                {stack.branches.map((branch, index) => branchBlock(stack, branch, index))}
              </Box>
            ))}
          </Box>
        )}
      </Box>
    )
  })
}
