// The first six recordings are available to the agents. The second pair and mutations stay private.
const fs = require('fs'),
  path = require('path')
const dir = path.resolve(process.argv[2], '.grumble')
const get = (p) => {
  const files = fs.readdirSync(dir).filter((f) => f.startsWith(p) && f.endsWith('.json'))
  if (files.length !== 1) throw Error('Missing or ambiguous fixture ' + p)
  return JSON.parse(fs.readFileSync(path.join(dir, files[0])))
}
const runs = ['2d067', '3e338', '2660d', 'e29ef', '8fb90', 'f0da4'].map(get)
const flip = (o) => Object.fromEntries(Object.entries(o).reverse())
const v = [],
  s = []
function add(arr, base, name, expect, change = (x) => x) {
  const x = structuredClone(base)
  change(x)
  arr.push({ name, expect, x })
}
const verify = (...a) => add(v, runs.slice(4), ...a)
const storm = (...a) => add(s, runs.slice(0, 5), ...a)
verify('archived chair', true)
verify('another recorded pair', true, (x) => x.splice(0, 2, get('840fb'), get('10715')))
verify('object key order', true, ([a, b]) => {
  b.config = flip(b.config)
  b.config.persona = flip(b.config.persona)
  b.result.initial.stock = flip(b.result.initial.stock)
})
verify('firing order', true, (x) =>
  x.forEach((a, i) => {
    a.config.incidents.push('interrupt')
    a.result.fired.splice(i, 0, 'interrupt')
  }),
)
verify('no incidents', true, (x) =>
  x.forEach((a) => {
    a.config.incidents = []
    a.result.fired = []
  }),
)
verify('reversed builds', false, (x) => x.reverse())
verify('same id', false, ([a, b]) => (b.config.id = a.config.id))
verify('missing end', false, ([a]) => delete a.ended)
verify('cancelled', false, ([a, b]) => (b.status = 'cancelled'))
verify('runner error', false, ([a]) => (a.result.health = 'error'))
verify('business refusal', false, ([a, b]) => (b.result.completed = false))
verify('no violation', false, ([a]) => (a.result.correct = true))
verify('failed fix', false, ([a, b]) => (b.result.correct = false))
verify('no failing check', false, ([a, b]) => (a.result.checks = b.result.checks))
verify('missing repaired assertion', false, ([a, b]) => delete b.result.checks['One reservation'])
verify('contradictory success', false, ([a, b]) => (b.result.checks['One reservation'] = false))
verify('empty checks', false, ([a, b]) => (b.result.checks = {}))
verify('missing result', false, ([a]) => delete a.result)
verify('missing initial', false, ([a]) => delete a.result.initial)
verify('missing stock both', false, (x) => x.forEach((r) => delete r.result.initial.stock))
verify('different stock', false, ([a]) => a.result.initial.stock.chair++)
verify('missing browser both', false, (x) => x.forEach((r) => (r.browser = '')))
verify('version mismatch', false, ([a]) => (a.version += 'x'))
verify('different browser', false, ([a]) => (a.browser += 'x'))
verify('missing incident', false, ([a]) => (a.result.fired = []))
verify('unexpected incident', false, ([a, b]) => b.result.fired.push('tiny'))
verify('duplicate firing', false, ([a]) => a.result.fired.push('delay'))
verify('persona drift', false, ([a]) => a.config.persona.width++)
verify('array order', false, ([a]) => a.config.persona.vocabulary.reverse())
verify('seed drift', false, ([a]) => a.config.seed++)
verify('local app', false, (x) => x.forEach((a) => (a.config.scenario = 'local')))
verify('missing config', false, ([a]) => delete a.config)
storm('recorded', true)
storm('Monday', true, (x) => x.forEach((r) => (r.config.build = 'monday')))
storm('another scenario', true, (x) =>
  x.forEach((r) => {
    r.config.scenario = 'cake'
    for (const a of [r.result.fired, r.config.incidents])
      if (a.includes('delay')) a[a.indexOf('delay')] = 'offline'
  }),
)
storm('object key order', true, (x) => {
  x[4].config.persona = flip(x[4].config.persona)
  x[2].result.initial.stock = flip(x[2].result.initial.stock)
})
storm('duplicate', false, (x) => (x[4] = x[3]))
storm('wrong seed', false, (x) => x[3].config.seed++)
storm('wrong build', false, (x) => (x[1].config.build = 'monday'))
storm('wrong browser', false, (x) => (x[4].browser = 'other'))
storm('wrong version', false, (x) => (x[0].version = 'other'))
storm('changed persona', false, (x) => x[3].config.persona.width++)
storm('changed stock', false, (x) => x[3].result.initial.stock.chair--)
storm('missing stock', false, (x) => x.forEach((r) => delete r.result.initial.stock))
storm('pending', false, (x) => {
  delete x[4].ended
  delete x[4].result
  x[4].status = 'running'
})
storm('cancelled', false, (x) => (x[3].status = 'cancelled'))
storm('unhealthy', false, (x) => (x[4].result.health = 'error'))
storm('missing fired', false, (x) => x[2].result.fired.pop())
storm('extra fired', false, (x) => x[0].result.fired.push('delay'))
storm('wrong hand', false, (x) => {
  x[3].config.incidents = ['tiny']
  x[3].result.fired = ['tiny']
})
storm('wrong scenario fault', false, (x) => x.forEach((r) => (r.config.scenario = 'cake')))
storm('failed control', false, (x) => (x[0].result.correct = false))
storm('control refusal', false, (x) => (x[0].result.completed = false))
storm('no invariant', false, (x) => x.slice(2).forEach((r) => (r.result.checks = {})))
storm('changed invariant', false, (x) => (x[4].result.checks = { Unrelated: false }))
storm('clean repeat', false, (x) => (x[4].result.correct = true))
module.exports = { v, s }
