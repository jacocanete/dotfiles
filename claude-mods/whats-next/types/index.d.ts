export type NextStep = {
  text: string
  /** What the step waits on the person for, such as "needs your OK"; empty when nothing. */
  waitsOn: string
  isDone: boolean
}

declare module 'claude-code' {
  interface PluginState {
    'whats-next': { step: Shaped<NextStep | null> }
  }
}
