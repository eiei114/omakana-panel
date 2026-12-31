.pragma library

// 外から来る文字列を、表示してよい長さの1行にする。
function clean(value, limit) {
  var text = String(value === undefined || value === null ? "" : value).replace(/[\u0000-\u001f\u007f\u2028\u2029]+/g, " ").trim()
  return text.length > limit ? text.slice(0, limit - 1) + "…" : text
}

// 期限と出力の上限をつけてコマンドを動かす。上限は、シェルのメモリーに入る前に効く。
// 上限を超えた分は読んで捨てるので、コマンドは途中で止まらない。コマンドがなければ 127 で終わる。
// 期限が来たら TERM を送り、コマンドが後始末を終えるのを待つ。5秒たっても終わらなければ KILL を送る。
// 内側の timeout は、シェルが終わって外側が消えても期限を守る。外側は、コマンドの子が出力を握ったまま残ったときのため。
var guard = 'set -o pipefail; limit=$1 seconds=$2; shift 2; command -v "$1" >/dev/null || exit 127; '
  + 'timeout --kill-after=5 "$seconds" "$@" | { head -c "$limit"; cat >/dev/null; }'

function bounded(seconds, bytes, command) {
  return ["timeout", "--kill-after=1", String(seconds + 6), "bash", "-c", guard, "bash", String(bytes), String(seconds)].concat(command)
}

function parse(raw) {
  try {
    var value = JSON.parse(raw)
    return value && typeof value === "object" && !Array.isArray(value) ? value : null
  } catch (e) {
    return null
  }
}

function count(value) {
  var n = Number(value)
  return isFinite(n) && n > 0 ? Math.floor(n) : 0
}

function version(value) {
  var match = /^v?(\d{1,4}(?:\.\d{1,4}){1,3})$/.exec(String(value || "").trim())
  return match ? match[1] : ""
}

function newer(candidate, current) {
  var a = version(candidate).split(".").map(Number)
  var b = version(current).split(".").map(Number)
  if (!version(candidate) || !version(current)) return false
  for (var i = 0; i < Math.max(a.length, b.length); i++)
    if ((a[i] || 0) !== (b[i] || 0)) return (a[i] || 0) > (b[i] || 0)
  return false
}

var agentNames = { claude: "Claude Code", codex: "Codex", pi: "Pi" }

function agentName(value) {
  var id = clean(value, 24)
  return agentNames.hasOwnProperty(id) ? agentNames[id] : id
}

// 通知の本文はマークアップとして読まれ、実体参照も戻されるので、形の似た字に替える。
function plainBody(value) {
  return String(value).replace(/</g, "‹").replace(/>/g, "›").replace(/&(?=#?[a-z0-9]+;)/gi, "＆")
}

// 0.2.0 までの Omakana は最適化の状態を返さない。そのときは null。
function optimize(value) {
  if (!value || typeof value !== "object" || Array.isArray(value)) return null
  var added = Array.isArray(value.added) ? value.added : []
  var words = []
  for (var i = 0; i < added.length && words.length < 30; i++)
    if (Array.isArray(added[i]) && clean(added[i][0], 24) && clean(added[i][1], 40))
      words.push({ reading: clean(added[i][0], 24), text: clean(added[i][1], 40) })
  return {
    auto: count(value.auto),
    agent: agentName(value.agent),
    supported: value.supported === true,
    running: value.running === true,
    pending: count(value.pending),
    corrected: count(value.corrected),
    result: value.result === "ok" || value.result === "failed" ? value.result : "",
    error: clean(value.error, 160),
    reason: ["timeout", "unreadable", "missing"].indexOf(value.reason) >= 0 ? value.reason : "agent",
    count: count(value.count),
    added: words
  }
}

function status(raw) {
  var value = parse(raw)
  if (!value) return null
  return {
    version: version(value.version),
    running: value.running === true,
    enabled: value.enabled === true,
    active: value.active === true,
    history: value.history === true,
    entries: count(value.entries),
    optimize: optimize(value.optimize)
  }
}

// 選べる件数。コマンドで決めた件数も並べる。
function thresholds(current) {
  var values = [0, 100, 300, 1000]
  if (current > 0 && values.indexOf(current) < 0) values.push(current)
  return values.sort(function(a, b) { return a - b })
}

// 打ち直したものと選び直したものを、見返す価値のある順に limit 件まで。
function review(raw, limit) {
  var value = parse(raw)
  var groups = value && value.groups && typeof value.groups === "object" ? value.groups : {}
  var rows = []
  var seen = {}
  var kinds = ["chosen", "cancelled", "retyped"]
  for (var k = 0; k < kinds.length; k++) {
    var items = Array.isArray(groups[kinds[k]]) ? groups[kinds[k]].slice(0, 200) : []
    // 新しいものほど後ろに並ぶ。
    for (var i = items.length - 1; i >= 0; i--) {
      var typed = clean(items[i] && items[i].raw, 40)
      if (!typed || seen[typed]) continue
      seen[typed] = true
      rows.push({ typed: typed, text: clean(items[i].text, 40), kind: kinds[k], count: count(items[i].count) })
    }
  }
  return rows.slice(0, limit)
}

if (typeof module !== "undefined") module.exports = { bounded: bounded, optimize: optimize, clean: clean, version: version, newer: newer, status: status, review: review, thresholds: thresholds, plainBody: plainBody }
