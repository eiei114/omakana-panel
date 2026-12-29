// node --test tests/
const test = require("node:test")
const assert = require("node:assert")
const fs = require("node:fs")
const path = require("node:path")
const vm = require("node:vm")

const source = fs.readFileSync(path.join(__dirname, "../Model.js"), "utf8").replace(/^\.pragma library$/m, "")
const module_ = { exports: {} }
vm.runInNewContext(source, { module: module_ })
const Model = module_.exports
const plain = (value) => JSON.parse(JSON.stringify(value))

test("reads the status and rejects anything else", () => {
  assert.deepEqual(plain(Model.status('{"version":"0.1.1","running":true,"enabled":true,"active":false,"history":true,"entries":12}')),
    { version: "0.1.1", running: true, enabled: true, active: false, history: true, entries: 12, optimize: null })
  // 0.1.0 は version を返さない
  assert.equal(Model.status('{"running":true}').version, "")
  for (const raw of ["", "null", "[]", "not json", '"text"']) assert.equal(Model.status(raw), null)
  assert.equal(Model.status('{"entries":"-5","version":"<b>1</b>"}').entries, 0)
  assert.equal(Model.status('{"version":"<b>1</b>"}').version, "")
})

test("reads the optimize state, which older versions do not have", () => {
  const read = (optimize) => plain(Model.status(JSON.stringify({ optimize })).optimize)
  assert.deepEqual(read({ auto: 300, agent: "fx", supported: true, running: false, pending: 12, corrected: 3, last: "2026-01-05T09:00:00+09:00",
    result: "ok", error: "", count: 1, added: [["おまーきー", "Omarchy"]] }),
    { auto: 300, agent: "fx", supported: true, running: false, pending: 12, result: "ok", error: "", count: 1, corrected: 3, reason: "agent",
      added: [{ reading: "おまーきー", text: "Omarchy" }] })
  for (const bad of [null, [], "text", 3]) assert.equal(read(bad), null)
  assert.deepEqual(read({ auto: "x", result: "<b>", added: [null, "x", ["only"], ["a", ""], ["b", "B\nC"]] }).added, [{ reading: "b", text: "B C" }])
  assert.equal(read({ agent: "claude" }).agent, "Claude Code")
  assert.equal(read({ agent: "constructor" }).agent, "constructor")
  assert.equal(read({ reason: "timeout" }).reason, "timeout")
  assert.equal(Model.plainBody("<b>AT&T</b> &lt;b&#62;"), "‹b›AT&T‹/b› ＆lt;b＆#62;")
  assert.equal(read({ auto: -5, result: "<b>" }).auto, 0)
  assert.equal(read({ result: "<b>" }).result, "")
})

test("offers the chosen threshold among the usual ones", () => {
  assert.deepEqual(plain(Model.thresholds(0)), [0, 100, 300, 1000])
  assert.deepEqual(plain(Model.thresholds(300)), [0, 100, 300, 1000])
  assert.deepEqual(plain(Model.thresholds(500)), [0, 100, 300, 500, 1000])
})

test("compares versions", () => {
  assert.ok(Model.newer("v0.2.0", "0.1.9"))
  assert.ok(Model.newer("0.1.10", "0.1.9"))
  assert.ok(Model.newer("1.0", "0.9.9"))
  assert.ok(!Model.newer("0.1.1", "0.1.1"))
  assert.ok(!Model.newer("0.1", "0.1.0"))
  assert.ok(!Model.newer("nightly", "0.1.0"))
  assert.ok(!Model.newer("v1.0.0<script>", "0.1.0"))
})

test("lists input to review, newest first, without repeats", () => {
  const raw = JSON.stringify({ groups: {
    chosen: [{ raw: "a", text: "A", count: 1 }, { raw: "b", text: "B", count: 2 }],
    cancelled: [{ raw: "c", text: "", count: 1 }],
    retyped: [{ raw: "a", text: "x", count: 1 }, { raw: "d", text: "D", count: 1 }],
    abandoned: [{ raw: "never", text: "", count: 1 }],
  } })
  assert.deepEqual(plain(Model.review(raw, 9)).map((row) => row.typed), ["b", "a", "c", "d"])
  assert.equal(Model.review(raw, 2).length, 2)
  for (const bad of ["", "{}", '{"groups":[]}', '{"groups":{"chosen":[null,{},5]}}']) assert.equal(Model.review(bad, 5).length, 0)
})

test("keeps text on one bounded line", () => {
  assert.equal(Model.clean("a\n\u0000b", 10), "a b")
  assert.equal(Model.clean("x".repeat(100), 40).length, 40)
  // 表示側は PlainText なので、マークアップはそのまま残す
  assert.equal(Model.clean('<img src="https://example.invalid/x">', 60), '<img src="https://example.invalid/x">')
})

test("every text is plain, and the catalogs match", () => {
  const root = path.join(__dirname, "..")
  const card = fs.readFileSync(path.join(root, "Card.qml"), "utf8")
  assert.equal(card.match(/: Text \{/g).length, card.match(/textFormat: Text\.PlainText/g).length)
  const en = JSON.parse(fs.readFileSync(path.join(root, "i18n/en.json")))
  const ja = JSON.parse(fs.readFileSync(path.join(root, "i18n/ja.json")))
  assert.deepEqual(Object.keys(ja).sort(), Object.keys(en).sort())
  const used = (card + fs.readFileSync(path.join(root, "BarWidget.qml"), "utf8")).matchAll(/\.tn?\("([^"]+)"/g)
  for (const [, key] of used) assert.ok(key in en, key)
})
