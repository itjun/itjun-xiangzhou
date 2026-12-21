// 普通网页使用引擎的 IndexedDB。内嵌试玩页由宿主提供独立、仅本机可用的记录。
async function prepareValleyStorage(config) {
  if (typeof window.claude?.use !== 'function') return
  config.focusCanvas = false
  config.persistentPaths = []
  const slots = [
    'valley-v1.json', 'valley-v1.json.bak', 'valley-record.json', 'options.json',
    'expedition-v31.json', 'expedition-times.json.standard', 'expedition-times.json.family',
    'valley-walk-v5.json', 'valley-walk-v5.json.chapter',
    'valley-walk-times.json.standard', 'valley-walk-times.json.family'
  ]
  const records = new Map()
  let documentRef
  let queue = Promise.resolve()
  let persisted = true

  function warn() {
    if (!persisted) return
    persisted = false
    const notice = document.createElement('div')
    notice.setAttribute('role', 'alert')
    notice.textContent = '进度暂时只能留在当前页面，关闭后可能丢失。'
    notice.style.cssText = 'position:fixed;top:12%;left:50%;transform:translateX(-50%);padding:10px 18px;background:#713b22;color:#fff3df;font:16px sans-serif;border-radius:10px;text-align:center;z-index:4;pointer-events:none'
    document.body.append(notice)
  }

  try {
    const db = await window.claude.use('db')
    if (!db) throw new Error('No local game storage')
    const ref = db.doc('adventures/four-bridges')
    const snapshot = await ref.get()
    const data = snapshot.data() || {}
    for (const slot of slots) {
      const value = data[slot]
      if (typeof value === 'string' && value.length <= 65536) records.set(slot, value)
    }
    documentRef = ref
  } catch (error) {
    warn()
  }

  window.valleyRecords = {
    hasRecord(slot) {
      return records.has(slot)
    },
    readRecord(slot) {
      return records.get(slot) || '{}'
    },
    putRecord(slot, json) {
      if (!slots.includes(slot) || json.length > 65536) return false
      if (json) records.set(slot, json)
      else records.delete(slot)
      if (documentRef) {
        const copy = Object.fromEntries(records)
        // 串行落盘，确保稍慢的上一次写入不会覆盖更近的检查点。
        queue = queue.then(() => documentRef.set(copy)).catch(warn)
      }
      return true
    }
  }
}
