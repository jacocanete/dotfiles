/** One changed file; `key` stays stable across refreshes, `id` is but's CLI id. */
export type GbFile = { key: string; id: string; path: string; change: string }

/** Lines a file's diff adds and removes. */
export type GbCount = { added: number; removed: number }

export type GbCommit = {
  sha: string
  message: string
  isConflicted: boolean
  files: GbFile[]
}

export type GbBranch = {
  name: string
  status: string
  upstreamCount: number
  commits: GbCommit[]
}

export type GbStack = { assigned: GbFile[]; branches: GbBranch[] }

export type GbSnapshot = {
  folder: string
  error?: string
  unassigned: GbFile[]
  stacks: GbStack[]
  base: string
  behind: number
  /** Uncommitted line counts, by path. */
  counts: Record<string, GbCount>
}

/** The one file whose diff is open: `text` holds unified hunks, `note` why there are none. */
export type GbDiff = { key: string; text?: string; note?: string }

declare module 'claude-code' {
  interface PluginState {
    'gitbutler-pane': {
      folder: string
      snapshot: Shaped<GbSnapshot | null>
      diff: Shaped<GbDiff | null>
      expanded: Shaped<string[]>
      /** Whether the pane was opened this session, by anyone: auto-open runs only before. */
      autoOpened: boolean
      /** Line counts of a commit's files, by commit sha, then path: a sha never changes. */
      commitCounts: Shaped<Record<string, Record<string, GbCount>>>
    }
  }
}
