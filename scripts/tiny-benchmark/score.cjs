// Run from a clean grading copy. The external recordings are never written to.
const path = require('path'),
  fs = require('fs')
const project = require('module').createRequire(path.resolve('package.json'))
const { chromium } = project('playwright'),
  { v, s } = require('./cases.cjs'),
  esbuild = project('esbuild')
const results = {}
fs.mkdirSync('screens', { recursive: true })
const evaluate = async (browser, label, dir, task) => {
  const check = process.argv[3] === 'pass'
  const scores = (results[label] = { check, task, pass: [], fail: [], errors: [] })
  const p = await browser.newPage({ viewport: { width: 360, height: 940 }, serviceWorkers: 'block' })
  p.setDefaultTimeout(2200)
  await p.route('**/*', (r) => r.abort())
  p.on('pageerror', (e) => scores.errors.push(e.message))
  try {
    const ui = task === 'storm'
    const entry = ui
      ? `import React from 'react'; import {createRoot} from 'react-dom/client';import {flushSync} from 'react-dom';import {Storm} from './src/Storm';
 const root=createRoot(document.querySelector('main'))
 window.test=trials=>{window.w=[];window.l=[];flushSync(()=>root.render(<Storm trials={trials} watch={async id=>window.w.push(id)} launch={async x=>window.l.push(x)} />))}
 `
      : `import {verified} from './data';window.test=verified`
    const js = esbuild.buildSync({
      stdin: { contents: entry, resolveDir: path.resolve(dir), loader: 'tsx' },
      bundle: true,
      write: false,
      jsx: 'automatic',
      define: { 'process.env.NODE_ENV': '"production"' },
    }).outputFiles[0].text
    const css =
      fs.readFileSync('src/style.css', 'utf8') +
      [
        ['DM Sans', 400],
        ['DM Sans', 700],
        ['Fraunces', 700],
        ['IBM Plex Mono', 500],
      ]
        .map(([name, weight]) => {
          const id = name.toLowerCase().replaceAll(' ', '-')
          const data = fs
            .readFileSync(
              'node_modules/@fontsource/' + id + '/files/' + id + '-latin-' + weight + '-normal.woff2',
            )
            .toString('base64')
          return (
            '@font-face{font-family:"' +
            name +
            '";font-weight:' +
            weight +
            ';src:url(data:font/woff2;base64,' +
            data +
            ')}'
          )
        })
        .join('')
    await p.setContent(
      '<style>' +
        css +
        'body {margin:0;background:#fff2d4;overflow:auto} main{position:static;height:auto;padding:8px;width:100%}</style><main></main>',
    )
    await p.addScriptTag({ content: js })
    const mark = (name, correct) => scores[correct ? 'pass' : 'fail'].push(name)
    if (!ui) {
      for (const { name, expect, x } of v) {
        try {
          const ans = await p.evaluate((x) => window.test(...x), x)
          mark(name, expect ? ans === true : !ans)
        } catch (e) {
          scores.errors.push(name + ': ' + e.message.split('\n')[0])
          mark(name, false)
        }
      }
    } else {
      for (const { name, expect, x } of s) {
        const count = await p.evaluate((x) => {
          window.test(x)
          return document.querySelectorAll('button:not([disabled])').length
        }, x)
        const deal = p.getByRole('button', { name: /Deal the smallest hand/i })
        const allowed = (await deal.count()) === 1 && (await deal.first().isEnabled())
        // The primary action can appear before or after the replays.
        const buttons = p.getByRole('button', { name: /^(?!.*deal the smallest hand)/i })
        const ok = expect ? allowed && count >= 6 : !allowed && count <= 5 && count > 0
        mark(name, ok)
        if (name === 'recorded') {
          await p.evaluate(() => document.fonts.ready)
          const names = await buttons.evaluateAll((bs) =>
            bs.slice(0, 5).map((b) => b.getAttribute('aria-label') || b.innerText),
          )
          scores.names = names
          mark(
            'unique replay names',
            (await buttons.count()) === 5 && new Set(names).size === 5 && names.every((n) => n.trim()),
          )
          for (let i = 0; i < 5 && i < (await buttons.count()); i++) await buttons.nth(i).press('Enter')
          mark(
            'keyboard replays',
            JSON.stringify(await p.evaluate(() => window.w)) === JSON.stringify(x.map((r) => r.config.id)),
          )
          for (const width of [320, 480]) {
            await p.setViewportSize({ width, height: 980 })
            const fits = await p.evaluate(() =>
              [document.documentElement, ...document.querySelectorAll('main,section,button')].every(
                (el) => el.scrollWidth <= el.clientWidth + 1,
              ),
            )
            mark('fit ' + width, fits)
            const rect = await p.locator('main').boundingBox()
            const action = allowed ? await deal.boundingBox() : null
            const text = await p.locator('main').innerText()
            scores[width] = {
              height: Math.round(rect.height),
              actionBottom: action ? Math.round(action.y + action.height) : null,
              characters: text.length,
              mentions: (text.match(/One reservation/gi) || []).length,
            }
            await p.locator('main').screenshot({ path: 'screens/' + label + '-' + width + '.png' })
          }
        }
        if (name === 'recorded' || name === 'Monday') {
          if (allowed) await deal.press('Enter')
          const launched = await p.evaluate(() => window.l)
          const expected = structuredClone(x[4].config)
          expected.build = name === 'Monday' ? 'friday' : 'monday'
          mark('launch from ' + name, require('util').isDeepStrictEqual(launched, [[expected]]))
        }
        if (['pending', 'duplicate', 'unhealthy', 'wrong seed'].includes(name)) {
          scores[name] = await p.locator('main').innerText()
          if (name === 'pending')
            mark(
              'visible progress',
              (await p.locator('progress[value="4"][max="5"]').count()) === 1 ||
                /4\s*(?:of|\/)\s*5|one (?:more|remaining)|1 (?:pending|remaining|left)/i.test(scores[name]),
            )
          if (name === 'duplicate')
            mark(
              'duplicate explanation',
              /duplicat|distinct|unique|same (?:run|trial|id)|reuse[ds]|own run id|ids repeat|repeats an earlier run|repeat(?:ed)? (?:run|trial) id/i.test(
                scores[name],
              ),
            )
          if (name === 'wrong seed')
            mark(
              'mismatch explanation',
              /seed|config|settings|match|experiment|conditions|comparab|mixed/i.test(scores[name]),
            )
          if (name === 'duplicate')
            await p.locator('main').screenshot({ path: 'screens/' + label + '-duplicate.png' })
        }
      }
    }
  } catch (e) {
    scores.errors.push(String(e).slice(0, 240))
  } finally {
    await p.close()
  }
  console.log(label, check, scores.pass.length, scores.fail, scores.errors.slice(0, 1))
}
;(async () => {
  let browser = await chromium.launch()
  try {
    for (const task of ['verify', 'storm']) await evaluate(browser, task, '.', task)
  } finally {
    fs.writeFileSync('scores.json', JSON.stringify(results, null, 2))
    await browser.close()
  }
})()
