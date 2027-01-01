import { atom, read, update } from 'claude-code'
import type { Register } from 'claude-code'

import type { NextStep } from '../types'

const step = atom({ plugin: 'whats-next', key: 'step' } as const, null, { shape: 'step-1' })

// The line the shared agent instructions ask for, whatever markdown it is dressed in.
const LINE = /^[ \t>*_#`-]*what[’']s next\b[*_` \t]*:[*_` \t]*(.+)$/gim
// Only what the person owes ("needs you", "needs your OK"): a step may hold a " · " or the word "needs" of its own.
const WAITS = /\s+·\s+(needs your?\b.*)$/i
// Emphasis around words, and not a step's own asterisks, as in `*.ts` or `src/*`.
const EMPHASIS = /`|\*\*(?=\w[^*]*\*\*)|(?<=\w)\*+(?=\s|$)/g
const DONE = /^nothing\b/i

function parseStep(answer: string): NextStep | null {
  // The last one: a reply may quote an earlier step before it ends on its own.
  const line = [...answer.matchAll(LINE)].pop()?.[1]?.replace(EMPHASIS, '').trim()
  if (!line) return null
  const waitsOn = WAITS.exec(line)?.[1] ?? ''
  const text = line.replace(WAITS, '').trim()
  return { text, waitsOn, isDone: waitsOn === '' && DONE.test(text) }
}

// What bodyColumns leaves out at the right for the engine's [-], which only the band's first row holds.
const COLLAPSE_COLUMNS = 5

export const register: Register = on => {
  on('turn.complete', async ($, e, next) => {
    // An interrupted or failed turn leaves the step as it was: it is still the next one.
    if (e.agentId === undefined && e.reason === 'answer') {
      const found = parseStep(e.answer)
      // Kept with the transcript, so a resume brings it back and /clear drops it.
      await update($, step, () => found, { lasts: 'transcript' })
    }
    return next(e)
  })

  on('ui.render', { component: 'AbovePrompt' }, async ($, e, next) => {
    const now = await read($, step)
    if (now === null || e.props.hasSurvey || e.props.view.agentId !== undefined) return next(e)

    const { Box, Text } = $.ui.resolve(e)
    // While Claude works the step is the last turn's, so it steps back.
    const isStale = e.props.isWorking
    const isWaiting = now.waitsOn !== '' && !isStale
    // The outline sets the step apart from the chat above it; the other surfaces draw a frame of
    // their own. A window too short for it gets the bare row, or the step would scroll away.
    const isFramed = e.surface === 'terminal' && e.props.maxRows >= 4
    const frame = {
      ...(e.surface === 'terminal' && { width: e.props.bodyColumns }),
      ...(isFramed && {
        // The blank first row leaves [-] its place, so the outline can end where the prompt's lines do.
        width: e.props.bodyColumns + COLLAPSE_COLUMNS,
        marginTop: 1,
        paddingX: 1,
        borderStyle: 'round',
        borderColor: isWaiting ? 'warning' : 'promptBorder',
      }),
    }

    if (now.isDone) {
      return (
        <Box gap={1} {...frame}>
          <Text color="success" dimColor={isStale}>✓</Text>
          <Text dimColor wrap="truncate-end" maxLines={1}>All done, nothing next</Text>
        </Box>
      )
    }

    return (
      <Box gap={2} {...frame}>
        <Box gap={1} flexShrink={1}>
          <Box flexShrink={0}>
            <Text color={isStale ? undefined : 'claude'} dimColor={isStale} weight="semibold">
              What's next:
            </Text>
          </Box>
          <Box flexShrink={1}>
            <Text dimColor={isStale} wrap="truncate-end" maxLines={1}>{now.text}</Text>
          </Box>
        </Box>
        {now.waitsOn !== '' && (
          <Box flexShrink={0}>
            <Text color={isStale ? undefined : 'warning'} dimColor={isStale}>
              ● {now.waitsOn}
            </Text>
          </Box>
        )}
      </Box>
    )
  })
}
