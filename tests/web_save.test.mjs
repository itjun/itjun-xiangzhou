import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { test } from 'node:test'
import { runInNewContext } from 'node:vm'

const adapter = readFileSync(new URL('../godot/web/save.js', import.meta.url), 'utf8')
const prepare = runInNewContext(adapter + '\nprepareValleyStorage', { window: {} })

test('普通页面沿用引擎自己的存储', async () => {
  const config = { focusCanvas: true, persistentPaths: ['/userfs'] }
  await prepare(config)
  assert.equal(config.focusCanvas, true)
  assert.deepEqual(config.persistentPaths, ['/userfs'])
})

test('内嵌页重开后同时保留全镇、闯关、标准与亲子成绩', async () => {
  let data = { 'valley-v1.json': '{"hero":3}', 'options.json': '{"sound":true}' }
  const ref = {
    get: async () => ({ data: () => data }),
    set: async next => {
      await new Promise(resolve => setImmediate(resolve))
      data = next
    }
  }
  async function open() {
    const window = { claude: { use: async () => ({ doc: () => ref }) } }
    await runInNewContext(adapter + '\nprepareValleyStorage({})', { window })
    return window.valleyRecords
  }
  const session = await open()
  assert.equal(session.putRecord('other', '{}'), false)
  assert.equal(session.putRecord('expedition-v31.json', 'x'.repeat(65537)), false)
  assert.equal(session.putRecord('expedition-v31.json', '{"stage":2}'), true)
  assert.equal(session.putRecord('expedition-v31.json', '{"stage":3}'), true)
  assert.equal(session.putRecord('expedition-times.json.standard', '{"seconds":100}'), true)
  assert.equal(session.putRecord('expedition-times.json.family', '{"seconds":200}'), true)
  assert.equal(session.putRecord('valley-walk-v5.json', '{"stage":6}'), true)
  assert.equal(session.putRecord('valley-walk-v5.json.chapter', '{"stage":2}'), true)
  assert.equal(session.putRecord('valley-walk-times.json.family', '{"seconds":121}'), true)
  assert.equal(session.putRecord('valley-walk-times.json.standard', '{"seconds":207}'), true)
  for (let i = 0; i < 12; i++) await new Promise(resolve => setImmediate(resolve))
  const again = await open()
  assert.equal(again.readRecord('valley-walk-v5.json'), '{"stage":6}')
  assert.equal(again.readRecord('valley-walk-v5.json.chapter'), '{"stage":2}')
  assert.equal(again.readRecord('valley-walk-times.json.family'), '{"seconds":121}')
  assert.equal(again.readRecord('valley-walk-times.json.standard'), '{"seconds":207}')
  assert.equal(again.readRecord('expedition-v31.json'), '{"stage":3}')
  assert.equal(again.readRecord('expedition-times.json.standard'), '{"seconds":100}')
  assert.equal(again.readRecord('expedition-times.json.family'), '{"seconds":200}')
  assert.equal(again.readRecord('valley-v1.json'), '{"hero":3}')
  assert.equal(again.readRecord('options.json'), '{"sound":true}')
})
