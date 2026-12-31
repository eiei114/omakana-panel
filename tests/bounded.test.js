// 期限と出力の上限を、本物の timeout と bash で確かめる。GNU coreutils がなければ飛ばす。
const { describe, test } = require("node:test")
const assert = require("node:assert")
const fs = require("node:fs")
const os = require("node:os")
const path = require("node:path")
const vm = require("node:vm")
const { spawn, spawnSync } = require("node:child_process")

const source = fs.readFileSync(path.join(__dirname, "../Model.js"), "utf8").replace(/^\.pragma library$/m, "")
const module_ = { exports: {} }
vm.runInNewContext(source, { module: module_ })
const bounded = (...args) => Array.from(module_.exports.bounded(...args))
// 標準エラー出力はパネルと同じく読まない。
const run = ([program, ...args]) => new Promise((resolve) => {
  const start = Date.now()
  const child = spawn(program, args, { stdio: ["ignore", "pipe", "ignore"] })
  let stdout = ""
  child.stdout.setEncoding("utf8").on("data", (text) => { stdout += text })
  child.on("close", (status) => resolve({ stdout, status, seconds: (Date.now() - start) / 1000 }))
})
const skip = !/GNU/.test(spawnSync("timeout", ["--version"], { encoding: "utf8" }).stdout || "") && "needs GNU timeout"

describe("a bounded command", { skip, concurrency: true }, () => {
  test("passes output, arguments and the exit code through", async () => {
    const result = await run(bounded(5, 100, ["bash", "-c", 'printf "%s|" "$@"; exit 3', "x", "a b", "$(id)", "';"]))
    assert.equal(result.stdout, "a b|$(id)|';|")
    assert.equal(result.status, 3)
    assert.equal((await run(bounded(5, 100, ["omakana-not-there"]))).status, 127)
  })

  test("keeps only the first bytes, and lets the command finish", async () => {
    const result = await run(bounded(10, 1000, ["bash", "-c", "head -c 20000000 /dev/zero | tr '\\0' x; exit 4"]))
    assert.equal(result.stdout.length, 1000)
    assert.equal(result.status, 4)
    assert.equal((await run(bounded(5, 0, ["echo", "text"]))).stdout, "")
  })

  test("stops a stalled or endless command", async () => {
    for (const command of [["sleep", "60"], ["yes"]]) {
      const result = await run(bounded(1, 1000, command))
      assert.equal(result.status, 124)
      assert.ok(result.stdout.length <= 1000)
      assert.ok(result.seconds < 4, `${result.seconds}`)
    }
  })

  test("lets a stopped command clean up, and kills one that will not stop", async () => {
    const folder = fs.mkdtempSync(path.join(os.tmpdir(), "omakana-panel-"))
    const mark = path.join(folder, "cleaned")
    const pid = path.join(folder, "pid")
    try {
      const tidy = await run(bounded(1, 10, ["bash", "-c", 'trap \'sleep 1; touch "$1"; exit 143\' TERM; while :; do sleep 0.1; done', "x", mark]))
      assert.equal(tidy.status, 124)
      assert.ok(fs.existsSync(mark))

      const stubborn = await run(bounded(1, 10, ["bash", "-c", 'trap "" TERM; echo $$ > "$1"; while :; do sleep 0.1; done', "x", pid]))
      assert.notEqual(stubborn.status, 0)
      assert.ok(stubborn.seconds < 9, `${stubborn.seconds}`)
      assert.throws(() => process.kill(Number(fs.readFileSync(pid, "utf8")), 0))
    } finally {
      fs.rmSync(folder, { recursive: true })
    }
  })

  test("does not wait for a child that keeps the output open", async () => {
    const result = await run(bounded(1, 10, ["bash", "-c", "set -m; sleep 12 & exit 0"]))
    assert.equal(result.status, 124)
    assert.ok(result.seconds < 9, `${result.seconds}`)
  })

  test("keeps the deadline when the shell goes away", async () => {
    const folder = fs.mkdtempSync(path.join(os.tmpdir(), "omakana-panel-"))
    const pid = path.join(folder, "pid")
    const wait = (ms) => new Promise((resolve) => setTimeout(resolve, ms))
    try {
      const [program, ...args] = bounded(2, 10, ["bash", "-c", 'echo $$ > "$1"; exec sleep 60', "x", pid])
      const child = spawn(program, args, { stdio: "ignore" })
      await wait(700)
      child.kill("SIGKILL")
      const helper = Number(fs.readFileSync(pid, "utf8"))
      process.kill(helper, 0)
      await wait(3000)
      assert.throws(() => process.kill(helper, 0))
    } finally {
      fs.rmSync(folder, { recursive: true })
    }
  })
})

test("the widget waits for no command without a deadline", () => {
  const widget = fs.readFileSync(path.join(__dirname, "../BarWidget.qml"), "utf8")
  const commands = widget.match(/^\s*(?:\w+\.command =|command:).*/gm)
  assert.equal(commands.length, 8)
  for (const line of commands) assert.match(line, /Model\.bounded\(\d+, \d+, /)
})
