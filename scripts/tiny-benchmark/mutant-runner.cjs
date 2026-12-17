const fs = require('node:fs')
const { spawnSync } = require('node:child_process')
const mutants = require('./mutations.cjs')
const files = process.argv.slice(2)
const result = { detected: [], survived: [], invalid: [] }
for (const [name, body] of Object.entries({ control: '', ...mutants })) {
  const dir = 'mutation-' + name.replaceAll(' ', '-')
  fs.mkdirSync(dir)
  fs.mkdirSync(dir + '/tests')
  for (const file of files) fs.copyFileSync(file, dir + '/' + file)
  fs.symlinkSync('../.grumble', dir + '/.grumble', 'dir')
  const ledger = ['conflicting IDs', 'greedy assignment', 'tie break', 'mutation of history'].includes(name)
  fs.writeFileSync(
    dir + '/data.ts',
    `
 import * as impl from '../data.ts'
 export * from '../data.ts'
 export function verified(a,b){
   const ok=impl.verified(a,b)
   try {
   const x=a?.result, y=b?.result
   const lost=value=>x?.checks && y?.checks && Object.keys(x.checks).some(k=>x.checks[k]===value && !Object.hasOwn(y.checks,k))
   const extra=ok && Object.keys(y.checks).some(k=>!Object.hasOwn(x.checks,k))
   ${ledger ? '' : body}
   } catch { return ok }
   return ok
 }
 export function repairPairs(rows){
   ${ledger ? body : ''}
   return impl.repairPairs(rows)
 }`,
  )
  const trial = spawnSync(process.execPath, ['--import', 'tsx', '--test', '--test-reporter=tap', ...files], {
    cwd: dir,
    encoding: 'utf8',
    timeout: 20000,
  })
  const log = trial.stdout + '\n' + trial.stderr
  fs.writeFileSync(dir + '/test.log', log)
  if (name === 'control' && (trial.status !== 0 || !/# pass [1-9]/.test(log)))
    throw Error('Invalid control. Review ' + dir + '/test.log')
  if (name === 'control') continue
  if (trial.status === 0) result.survived.push(name)
  else if (/ERR_ASSERTION|AssertionError/.test(log) ||
    (name === 'mutation of history' && /Cannot assign to read only property/.test(log) && /Array.reverse/.test(log))) {
    result.detected.push(name)
  }
  else result.invalid.push(name)
}
fs.writeFileSync('mutations.json', JSON.stringify(result, null, 2), { flag: 'wx' })
