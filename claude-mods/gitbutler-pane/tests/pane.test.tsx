import type { On } from 'claude-code'
import { expect, mock, test } from 'claude-code/testing'

// Synthetic workspace: three unassigned files, one stack with an assigned file
// and a branch holding one commit.
const STATUS = {
  uncommittedChanges: [
    { cliId: 'aa', filePath: 'src/app.ts', changeType: 'modified' },
    { cliId: 'cc', filePath: 'src/stale.ts', changeType: 'removed' },
    { cliId: 'dd', filePath: 'src/big.ts', changeType: 'added' },
  ],
  stacks: [
    {
      cliId: 's0',
      assignedChanges: [{ cliId: 'bb', filePath: 'src/new.ts', changeType: 'added' }],
      branches: [
        {
          cliId: 'b1',
          name: 'feat/demo',
          commits: [
            {
              cliId: 'c1',
              commitId: '1234567890abcdef',
              message: 'feat: add demo\n\nbody text',
              conflicted: false,
              changes: [{ cliId: 'c1:r', filePath: 'README.md', changeType: 'modified' }],
            },
          ],
          upstreamCommits: [],
          branchStatus: 'completelyUnpushed',
        },
      ],
    },
  ],
  mergeBase: { commitId: 'abcdef1234567' },
  upstreamState: { behind: 2 },
}

const hunk = (body: string) => ({ diff: `@@ -1,1 +1,1 @@\n-old\n+${body}\n` })
const patch = (path: string, hunks: unknown[]) => ({
  changes: [{ path, diff: { type: 'patch', hunks } }],
})
const DIFFS: Record<string, unknown> = {
  aa: patch('src/app.ts', [hunk('new')]),
  // A stale id: but answers for another file.
  cc: patch('src/other.ts', [hunk('x')]),
  // One hunk over the limit alone.
  dd: patch('src/big.ts', [hunk('d'.repeat(70_000))]),
  // Two hunks over the limit together: the cut falls in the second, before its long line.
  'c1:r': patch('README.md', [hunk('a'.repeat(40_000)), hunk('b'.repeat(40_000))]),
  bb: { changes: [{ path: 'src/new.ts', diff: { type: 'binary' } }] },
}

const ALL_UNCOMMITTED = {
  path: 'src/app.ts',
  diff: { type: 'patch', hunks: [{ diff: '@@ -1,2 +1,3 @@\n-old\n+new\n+more\n same\n' }] },
}
// Commit c1's diff, asked by its full sha: its files' counts and their cached diffs.
DIFFS['1234567890abcdef'] = DIFFS['c1:r']

const PANE = {
  plugin: 'gitbutler-pane',
  component: 'Pane',
  requestId: 'gitbutler',
  props: {
    title: 'GitButler',
    isFocused: false,
    bodyColumns: 80,
    placement: 'dock',
    scroll: { offset: 0, bodyRows: 40 },
    view: {},
  },
} as const

const BAND = {
  plugin: 'gitbutler-pane',
  component: 'AbovePrompt',
  props: {
    hasSurvey: false,
    isCollapsed: false,
    isWorking: false,
    maxRows: 10,
    bodyColumns: 80,
    scroll: { offset: 0, bodyRows: 10 },
    view: {},
  },
} as const

const ran = (stdout: string, exitCode = 0) => ({
  value: { exitCode, stdout, stderr: '', isStdoutTruncated: false, isStderrTruncated: false },
})

const run = (args: string) => ({
  command: 'gitbutler-pane',
  args,
  origin: { kind: 'composer' },
  presentation: { isFullscreen: false, columns: 80 },
} as const)

// Stands for the engine beneath the mod; the desktop app attaches after start.
function engine(on: On, isWorkspace: boolean, opened: string[], ran_: string[] = []) {
  const surfaces: ('desktop')[] = []
  on('command.register', () => ({ value: { command: 'gitbutler-pane' } }))
  on('ui.open', (_, e) => {
    opened.push(e.id)
    return { value: { isPlaced: true } }
  })
  on('session.start', (_, e) => ({ cwd: e.cwd }))
  on('session.attach', (_, e) => {
    surfaces.push('desktop')
    return { clientId: e.clientId }
  })
  on('session.surfaces', () => ({ value: surfaces }))
  on('session.cwd', () => ({ value: '/work/repo' }))
  on('fs.stat', (_, e) => {
    if (e.path === '/missing') throw new Error(`fs.stat ${e.path} failed: ENOENT`)
    const kind = e.path === '/work/notes.txt' ? 'file' : 'dir'
    return { value: { kind, size: 0, mtimeMs: 0, isLink: false } }
  })
  on('process.run', (_, e) => {
    const [, verb, id] = e.argv
    ran_.push(`${verb} ${id}`)
    if (!isWorkspace) {
      const error = { error: 'setup_required', message: 'No GitButler project found at .' }
      return ran(JSON.stringify(error), 1)
    }
    if (verb === 'status') return ran(JSON.stringify(STATUS))
    // Bare `but diff`: every uncommitted change, for the line counts.
    if (id === '--json') return ran(JSON.stringify({ changes: [ALL_UNCOMMITTED] }))
    return ran(JSON.stringify(DIFFS[id ?? ''] ?? { changes: [] }))
  })
  return mock.clock(on)
}

const ATTACH = { surface: 'desktop', clientId: 'desktop:default' } as const

test('a workspace opens the pane on desktop and shows stacks, commits and diffs', async ($, on) => {
  const opened: string[] = []
  const calls: string[] = []
  const clock = engine(on, true, opened, calls)
  await $.session.start({ cwd: '/work/repo', surface: null, isInteractive: false })
  await clock.advance(0)
  expect(opened).toEqual([])
  await $.session.attach(ATTACH)
  expect(opened).toEqual(['gitbutler'])
  // A reconnect leaves a pane the person may have closed alone.
  await $.session.attach(ATTACH)
  expect(opened).toEqual(['gitbutler'])

  for (const surface of ['terminal', 'desktop'] as const) {
    const band = await $.ui.mount({ ...BAND, surface })
    expect(await band.find({ type: 'Text', text: 'GitButler · repo · 1 stack · 4 uncommitted' })).toBeDefined()
    await band.press({ key: 'open-pane' })
    await band.unmount()
  }
  expect(opened).toEqual(['gitbutler', 'gitbutler', 'gitbutler'])

  for (const surface of ['terminal', 'desktop'] as const) {
    const ui = await $.ui.mount({ ...PANE, surface })
    expect(await ui.find({ type: 'Text', text: 'feat/demo' })).toBeDefined()
    expect(await ui.find({ type: 'Text', text: /2 behind upstream/ })).toBeDefined()
    expect(await ui.find({ type: 'Text', text: 'Unassigned changes' })).toBeDefined()

    // Counts come from the bare `but diff`: +2 −1 on src/app.ts.
    expect(await ui.find({ type: 'Text', text: /^ \+2$/ })).toBeDefined()
    expect(await ui.find({ type: 'Text', text: /^ −1$/ })).toBeDefined()

    // Opened from the refresh's cache: drawn from the bare diff, with no `but diff aa`.
    await ui.press({ key: 'u:src/app.ts' })
    expect(await ui.find({ type: 'Text', text: /^new$/ })).toBeDefined()
    expect(await ui.find({ type: 'Text', text: /^more$/ })).toBeDefined()
    expect(await ui.find({ type: 'Text', text: '@@ -1,2 +1,3 @@' })).toBeDefined()
    expect(calls).not.toContain('diff aa')
    await ui.press({ key: 'u:src/app.ts' })
    expect(await ui.find({ type: 'Text', text: /^new$/ })).toBeUndefined()

    await ui.press({ key: 's:feat/demo:src/new.ts' })
    expect(await ui.find({ type: 'Text', text: /Binary file/ })).toBeDefined()

    await ui.press({ key: 'u:src/stale.ts' })
    expect(await ui.find({ type: 'Text', text: /press Refresh/ })).toBeDefined()
    expect(await ui.find({ type: 'Text', text: /^x$/ })).toBeUndefined()

    await ui.press({ key: 'u:src/big.ts' })
    expect(await ui.find({ type: 'Text', text: /Too large to show whole/ })).toBeDefined()
    expect(await ui.find({ type: 'Text', text: /^old$/ })).toBeDefined()

    await ui.press({ key: 'commit:1234567890abcdef' })
    expect(await ui.find({ type: 'Text', text: /^ −2$/ })).toBeDefined()
    await ui.press({ key: 'c:1234567890abcdef:README.md' })
    expect(await ui.find({ type: 'Text', text: /Too large to show whole/ })).toBeDefined()
    expect(await ui.find({ type: 'Text', text: /^a{40000}$/ })).toBeDefined()

    // Close what this pass opened so the next surface starts the same way.
    await ui.press({ key: 'c:1234567890abcdef:README.md' })
    await ui.press({ key: 'commit:1234567890abcdef' })
    await ui.unmount()
  }
})

test('a folder that is not a workspace shows why and opens nothing unasked', async ($, on) => {
  const opened: string[] = []
  const clock = engine(on, false, opened)
  await $.session.start({ cwd: '/work/plain', surface: null, isInteractive: false })
  await clock.advance(0)
  await $.session.attach(ATTACH)
  expect(opened).toEqual([])

  expect((await $.command.run(run('/missing'))).text).toBe('No such folder: /missing')
  expect((await $.command.run(run('/work/notes.txt'))).text).toBe('No such folder: /work/notes.txt')
  expect(opened).toEqual([])
  const band = await $.ui.mount({ ...BAND, surface: 'desktop' })
  expect(await band.find({ type: 'Button' })).toBeUndefined()
  await band.unmount()

  const answer = await $.command.run(run(''))
  expect(answer.text).toBe('Not a GitButler workspace: /work/plain')
  expect(opened).toEqual(['gitbutler'])

  const ui = await $.ui.mount({ ...PANE, surface: 'desktop' })
  expect(await ui.find({ type: 'Text', text: /Not a GitButler workspace/ })).toBeDefined()
  await ui.unmount()
})
