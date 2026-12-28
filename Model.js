.pragma library

// 外から来る文字列を、表示してよい長さの1行にする。
function clean(value, limit) {
  var text = String(value === undefined || value === null ? "" : value).replace(/[\u0000-\u001f\u007f\u2028\u2029]+/g, " ").trim()
  return text.length > limit ? text.slice(0, limit - 1) + "…" : text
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

function status(raw) {
  var value = parse(raw)
  if (!value) return null
  return {
    version: version(value.version),
    running: value.running === true,
    enabled: value.enabled === true,
    active: value.active === true,
    history: value.history === true,
    entries: count(value.entries)
  }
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

if (typeof module !== "undefined") module.exports = { clean: clean, version: version, newer: newer, status: status, review: review }
