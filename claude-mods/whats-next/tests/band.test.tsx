import type { On } from 'claude-code'
import { expect, test } from 'claude-code/testing'

const band = (props = {}) =>
  ({
    plugin: 'whats-next',
    component: 'AbovePrompt',
    surface: 'terminal',
    props: {
      hasSurvey: false,
      isCollapsed: false,
      isWorking: false,
      maxRows: 10,
      bodyColumns: 80,
      scroll: { offset: 0, bodyRows: 10 },
      view: {},
      ...props,
    },
  }) as const

// Stands for the engine beneath the mod: an empty band, and a turn's own answer.
function engine(on: On) {
  on('turn.complete', (_, e) => ({ text: e.answer }))
  on('ui.render', ($, e) => {
    const { Text } = $.ui.resolve(e)
    return <Text>empty</Text>
  })
}

const turn = (answer: string, more = {}) =>
  ({ answer, durationMs: 1, isAborted: false, turnId: 't', reason: 'answer', ...more }) as const

test('the last line of a reply shows, with what it waits on', async ($, on) => {
  engine(on)
  await $.turn.complete(turn("Done.\n\n**What's next:** Set up `TickTick` · on the PC · needs your OK"))
  const ui = await $.ui.mount(band())
  expect(await ui.find({ type: 'Text', text: /^Set up TickTick · on the PC$/ })).toBeDefined()
  expect(await ui.find({ type: 'Text', text: /needs your OK/ })).toBeDefined()
  await ui.unmount()
})

test('a step that waits on nobody has no marker', async ($, on) => {
  engine(on)
  await $.turn.complete(turn('What’s next: Check what the build needs'))
  const ui = await $.ui.mount(band())
  expect(await ui.find({ type: 'Text', text: /^Check what the build needs$/ })).toBeDefined()
  expect(await ui.find({ type: 'Text', text: /●/ })).toBeUndefined()
  await ui.unmount()
})

test('finished work shows the quiet done row', async ($, on) => {
  engine(on)
  await $.turn.complete(turn("What's next: nothing, all done"))
  const ui = await $.ui.mount(band())
  expect(await ui.find({ type: 'Text', text: /All done/ })).toBeDefined()
  await ui.unmount()
})

test('subagents and interrupted turns keep the step; a reply without a line drops it', async ($, on) => {
  engine(on)
  await $.turn.complete(turn("What's next: Ship it"))
  await $.turn.complete(turn("What's next: Other", { agentId: 'a1' }))
  await $.turn.complete(turn('', { reason: 'aborted', isAborted: true }))
  let ui = await $.ui.mount(band())
  expect(await ui.find({ type: 'Text', text: /^Ship it$/ })).toBeDefined()
  await ui.unmount()

  await $.turn.complete(turn('Just an answer.'))
  ui = await $.ui.mount(band())
  expect(await ui.find({ type: 'Text', text: /^empty$/ })).toBeDefined()
  await ui.unmount()
})

test('a survey and an agent transcript get the band to themselves', async ($, on) => {
  engine(on)
  await $.turn.complete(turn("What's next: Ship it"))
  for (const props of [{ hasSurvey: true }, { view: { agentId: 'a1' } }]) {
    const ui = await $.ui.mount(band(props))
    expect(await ui.find({ type: 'Text', text: /^empty$/ })).toBeDefined()
    await ui.unmount()
  }
})

test('it draws on every surface, and while Claude works', async ($, on) => {
  engine(on)
  await $.turn.complete(turn("What's next: Ship it · needs you"))
  for (const surface of ['terminal', 'desktop', 'vscode', 'mobile'] as const) {
    const ui = await $.ui.mount({ ...band({ isWorking: true }), surface })
    expect(await ui.find({ type: 'Text', text: /^Ship it$/ })).toBeDefined()
    await ui.unmount()
  }
})

test('markdown around the line goes, and the asterisks of a step stay', async ($, on) => {
  engine(on)
  const shown = [
    ["`What's next: Ship it`", 'Ship it'],
    ["**What's next: Ship it**", 'Ship it'],
    ["*What's next:* Ship **the mod** now", 'Ship the mod now'],
    ["What's next: Rename *.ts in src/*", 'Rename *.ts in src/*'],
  ] as const
  for (const [answer, text] of shown) {
    await $.turn.complete(turn(answer))
    const ui = await $.ui.mount(band())
    const texts = (await ui.findAll({ type: 'Text' })).map(one => one.text)
    expect(texts).toContain(text)
    await ui.unmount()
  }
})

test('a step that waits on the person is never shown as done', async ($, on) => {
  engine(on)
  await $.turn.complete(turn("What's next: nothing until you approve · needs your OK"))
  const ui = await $.ui.mount(band())
  expect(await ui.find({ type: 'Text', text: /All done/ })).toBeUndefined()
  expect(await ui.find({ type: 'Text', text: /needs your OK/ })).toBeDefined()
  await ui.unmount()
})
