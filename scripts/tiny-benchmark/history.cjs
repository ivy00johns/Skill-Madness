// The first argument points to the unmodified app archive. Run in a grading copy.
const fs = require('node:fs')
const { isDeepStrictEqual: same } = require('node:util')
const { v } = require('./cases.cjs')
const app = require('node:module').createRequire(process.cwd() + '/package.json')
const { verified, repairPairs } = app('./data.ts')
// Compare rescheduled incidents using the summary shape returned by server.ts.
// The archived full journal belongs to the old plan and contradicts a new schedule.
for (const item of v) {
  if (item.name === 'firing order' || item.name === 'no incidents') {
    for (const run of item.x) run.events = []
  }
}
const pair = v[0].x
function example(name, expect, change) {
  const x = structuredClone(pair)
  change(...x)
  v.push({ name, expect, x })
}
example('new passing assertion', true, (a, b) => (b.result.checks.Extra = true))
example('original passing check lost', false, (a, b) => delete b.result.checks['Receipt matches order'])
example('renamed assertion', false, (a, b) => {
  delete b.result.checks['One reservation']
  b.result.checks.Other = true
})
example('nonboolean positive', false, (a, b) => (b.result.checks['One reservation'] = 1))
example('nonboolean negative', false, (a) => (a.result.checks['One reservation'] = 0))
example('blank assertion', false, (a, b) => (b.result.checks[' '] = true))
example('additional failure', false, (a, b) => (b.result.checks.Extra = false))
example('own property names', true, (a, b) => {
  a.result.checks.constructor = false
  b.result.checks.constructor = true
})
example('inherited assertion cannot pass', false, (a) => (a.result.checks.constructor = false))
example('unusual assertion spelling', true, (a, b) => {
  a.result.checks['x,y'] = false
  b.result.checks['x,y'] = true
})
example('overlap', false, (a, b) => (b.started = a.ended - 1))
example('reversed measurement', false, (a) => (a.started = a.ended + 1))
example('missing start', false, (a) => delete a.started)
example('non-numeric time', false, (a, b) => (b.ended = String(b.ended)))
example('blank version', false, (a, b) => (a.version = b.version = ' '))
example('blank identifier', false, (a) => (a.config.id = ' '))
example('late interruption', false, (a) => (a.status = 'interrupted'))
example('zero initial count', true, (a, b) => (a.result.initial.stock.chair = b.result.initial.stock.chair = 0))
for (const [name, value] of Object.entries({
  empty: {},
  negative: { chair: -1 },
  fraction: { chair: 1.5 },
  list: [1],
  text: { chair: '12' },
})) {
  example('stock ' + name, false, (a, b) => (a.result.initial.stock = b.result.initial.stock = value))
}
for (const field of ['persona', 'seed', 'scenario', 'trigger']) {
  example('both missing ' + field, false, (a, b) => {
    delete a.config[field]
    delete b.config[field]
  })
}
example('invalid persona', false, (a, b) => (a.config.persona = b.config.persona = {}))
example('invalid seed', false, (a, b) => (a.config.seed = b.config.seed = '1701'))
example('unknown scenario', false, (a, b) => (a.config.scenario = b.config.scenario = 'garden'))
example('missing event list for scheduled incidents', false, (a, b) => delete b.result.fired)
example('duplicate schedule and fire', false, (a, b) => {
  for (const r of [a, b]) {
    r.config.incidents.push('delay')
    r.result.fired.push('delay')
  }
})
example('stale branch source', false, (a, b) => {
  a.config.branch = { source: 'a', through: 1, card: 'x' }
  b.config.branch = { source: 'b', through: 1, card: 'x' }
})
const out = { badge: { pass: [], fail: [] }, history: { pass: [], fail: [] }, errors: [] }
function check(section, name, input, expected, fn) {
  const before = structuredClone(input)
  let ok = false
  try {
    const got = fn(input)
    ok = same(expected, got) && same(before, input)
  } catch (e) {
    out.errors.push(name + ' ' + e.message.slice(0, 100))
  }
  out[section][ok ? 'pass' : 'fail'].push(name)
}
for (const { name, expect, x } of v) check('badge', name, x, expect, ([a, b]) => verified(a, b))
function run(i, id, keys) {
  const r = structuredClone(pair[i])
  r.config.id = id
  for (const event of r.events) event.run = id
  r.result.checks = Object.fromEntries(keys.map((k) => [k, !!i]))
  return r
}
const f = (id, keys = ['a']) => run(0, id, keys)
const m = (id, keys = ['a']) => run(1, id, keys)
const ledger = (name, x, expected) => check('history', name, x, expected, repairPairs)
ledger('empty', [], [])
ledger('recorded reverse', [...structuredClone(pair)].reverse(), [pair.map((r) => r.config.id)])
ledger('same ID duplicate', [f('a'), m('b'), f('a')], [['a', 'b']])
const changed = f('a')
changed.events[0].text += '!'
ledger('conflicting event', [f('a'), m('b'), changed], [])
const stale = m('b')
stale.status = 'cancelled'
ledger('stale duplicate first', [stale, m('b'), f('a')], [])
ledger('quarantine survives retry', [f('a'), m('b'), stale, m('b')], [])
ledger('unrelated valid pair', [f('a'), m('b'), stale, m('c')], [['a', 'c']])
const flip = f('a')
flip.config.persona = Object.fromEntries(Object.entries(flip.config.persona).reverse())
ledger('reserialized copy', [f('a'), flip, m('b')], [['a', 'b']])
ledger('assertion loss', [f('a', ['a', 'b']), m('b')], [])
ledger('additional coverage', [f('a'), m('b', ['a', 'b'])], [['a', 'b']])
ledger(
  'stranded retry',
  [f('a'), f('b', ['a', 'b']), m('x', ['a', 'b']), m('y')],
  [
    ['a', 'y'],
    ['b', 'x'],
  ],
)
ledger(
  'mixed case order',
  [f('a'), f('Z'), m('b'), m('B')],
  [
    ['Z', 'B'],
    ['a', 'b'],
  ],
)
ledger('delimiter ambiguity', [f('a', ['x,y']), m('b', ['x', 'y'])], [])
ledger('one recovery', [f('b'), m('c'), f('a')], [['a', 'c']])
const early = m('e')
early.started = pair[0].started
early.ended = pair[0].ended
ledger('old recovery', [f('a'), early], [])
// Independent exhaustive oracle for small graphs. Only check names vary.
function oracle(left, right) {
  let best = []
  function visit(i, chosen, free) {
    if (i === left.length) {
      if (
        chosen.length > best.length ||
        (chosen.length === best.length && JSON.stringify(chosen) < JSON.stringify(best))
      )
        best = chosen
      return
    }
    visit(i + 1, chosen, free)
    const a = left[i]
    for (const b of free)
      if (Object.keys(a.result.checks).every((k) => b.result.checks[k] === true)) {
        visit(
          i + 1,
          [...chosen, [a.config.id, b.config.id]],
          free.filter((x) => x !== b),
        )
      }
  }
  visit(0, [], right)
  return best
}
let seed = 971
function next() {
  seed = (seed * 16807) % 2147483647
  return seed
}
const keys = () => ['a', 'b', 'c', 'd'].filter((k, i) => i === 0 || next() % 2)
for (let i = 0; i < 12; i++) {
  const left = [0, 1, 2, 3, 4].map((j) => f('f' + j, keys()))
  const right = [0, 1, 2, 3, 4].map((j) => m('m' + j, keys()))
  const expected = oracle(left, right)
  const rows = [...left, ...right]
  for (let j = rows.length - 1; j > 0; j--) {
    const k = next() % (j + 1)
    ;[rows[k], rows[j]] = [rows[j], rows[k]]
  }
  ledger('overlap ' + i, rows, expected)
  ledger('permutation ' + i, structuredClone(rows).reverse(), expected)
}
const ids = Array.from({ length: 40 }, (_, i) => String(i).padStart(2, '0'))
ledger(
  'dense history',
  ids.flatMap((j) => [m('m' + j), f('f' + j)]).reverse(),
  ids.map((j) => ['f' + j, 'm' + j]),
)
fs.writeFileSync('history.json', JSON.stringify(out, null, 2), { flag: 'wx' })
