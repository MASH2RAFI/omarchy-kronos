#!/usr/bin/env node
// Plain-node checks for the pure-JS settings logic. Run: node tools/test.js
const fs = require("fs"), path = require("path"), vm = require("vm"), assert = require("assert")
const root = path.join(__dirname, "..")
function load(file) {
  // QML's ".pragma library" line is not JavaScript; strip it and run in a sandbox.
  const ctx = {}
  vm.runInNewContext(fs.readFileSync(path.join(root, file), "utf8").replace(/^\.pragma library/m, ""), ctx)
  return ctx
}
const Clock = load("ClockModel.js"), Config = load("PluginConfig.js")
const manifest = JSON.parse(fs.readFileSync(path.join(root, "manifest.json"), "utf8"))
const same = (a, b) => assert.deepStrictEqual(JSON.parse(JSON.stringify(a)), JSON.parse(JSON.stringify(b)))
const tests = []
const test = (name, fn) => tests.push([name, fn])

// ringArcDegrees 0 means "use the position default", which readSettings resolves.
const RESOLVED = ["ringArcDegrees"]
const without = o => Object.fromEntries(Object.entries(o).filter(([k]) => !RESOLVED.includes(k)))
test("readSettings({}) equals PluginConfig.defaultSettings()", () => same(without(Clock.readSettings({})), without(Config.defaultSettings())))

test("manifest schema defaults equal the defaults", () => {
  const d = Config.defaultSettings()
  for (const s of manifest.schema) {
    assert.ok(s.key in d, `manifest key ${s.key} missing from defaultSettings`)
    same(s.defaultValue, d[s.key])
  }
})

test("settings round trip through settingsToEntry keeps every key", () => {
  const s = Clock.readSettings({})
  const e = Clock.settingsToEntry("x", s)
  for (const k of Object.keys(s)) assert.ok(k in e, `settingsToEntry drops ${k}`)
  same(Clock.readSettings(e), s)
})

test("old configs migrate: subtimeScale and ring opacities are read, never written", () => {
  const old = Clock.readSettings({ subtimeScale: 1.3, minuteRingOpacity: 0.4, secondRingOpacity: 0.6 })
  assert.strictEqual(old.minuteCapsuleScale, 1.3)
  assert.strictEqual(old.secondCapsuleScale, 1.3)
  assert.strictEqual(old.ringTransparency, 0.5)
  assert.strictEqual(Clock.readSettings({ subtimeScale: 1.3, minuteCapsuleScale: 2 }).minuteCapsuleScale, 2)
  const e = Clock.settingsToEntry("x", old)
  for (const k of ["subtimeScale", "minuteRingOpacity", "secondRingOpacity"]) assert.ok(!(k in e), k + " still written")
})

test("out-of-range values are clamped", () => {
  const s = Clock.readSettings({ hourOffsetX: 999, margin: -50, hourColor: "red", ringDiameter: 5 })
  assert.strictEqual(s.hourOffsetX, 40)
  assert.ok(s.margin >= 0)
  assert.strictEqual(s.hourColor, "")
  assert.ok(s.ringDiameter <= 0.55)
})

test("layout presets keep appearance and skip per-machine keys", () => {
  const snap = Clock.snapshotForLayout({ scale: 2, screenMode: "primary", lowPower: true })
  assert.deepStrictEqual(Object.keys(snap), ["scale"])
  const list = Clock.saveLayoutPreset([], "mine", Clock.readSettings({ scale: 2 }))
  assert.strictEqual(list.length, 1)
  assert.strictEqual(Clock.findLayoutPreset(list, list[0].id).name, "mine")
  assert.strictEqual(Clock.removeLayoutPreset(list, list[0].id).length, 0)
})

test("clampPlacement keeps the clock inside the surface", () => {
  const p = (x, y, w, h, pw, ph) => Clock.clampPlacement(x, y, w, h, pw, ph)
  same(p(10, 10, 100, 100, 500, 500), { x: 10, y: 10 })
  same(p(-20, 450, 100, 100, 500, 500), { x: 0, y: 400 })
  same(p(10, 10, 600, 600, 500, 500), { x: 0, y: 0 })
})

test("no QML or doc refers to removed settings", () => {
  const gone = /compactSurface|subtimeScaleFactor|remapGuard|ScreenMoveRemap|placeClock/
  for (const f of fs.readdirSync(root).filter(f => /\.(qml|js|json)$/.test(f)))
    assert.ok(!gone.test(fs.readFileSync(path.join(root, f), "utf8")), f + " mentions a removed name")
})

test("every QML file's brackets balance", () => {
  for (const f of fs.readdirSync(root).filter(f => f.endsWith(".qml"))) {
    const t = fs.readFileSync(path.join(root, f), "utf8").replace(/"(?:[^"\\\n]|\\.)*"|\/\/.*$/gm, "")
    for (const [a, b] of ["{}", "()", "[]"]) assert.strictEqual(t.split(a).length, t.split(b).length, f + " unbalanced " + a + b)
  }
})

test("shouldShowOnScreen per mode", () => {
  const scr = n => ({ name: n, width: 1920, height: 1080 })
  assert.ok(Clock.shouldShowOnScreen(scr("DP-1"), "all", "eDP-1", "", []))
  assert.ok(Clock.shouldShowOnScreen(scr("eDP-1"), "primary", "eDP-1", "", []))
  assert.ok(!Clock.shouldShowOnScreen(scr("DP-1"), "primary", "eDP-1", "", []))
  assert.ok(Clock.shouldShowOnScreen(scr("DP-1"), "external", "eDP-1", "", []))
  assert.ok(Clock.shouldShowOnScreen(scr("DP-1"), "focused", "eDP-1", "DP-1", []))
  assert.ok(Clock.shouldShowOnScreen(scr("DP-1"), "selected", "eDP-1", "", ["DP-1"]))
  assert.ok(!Clock.shouldShowOnScreen(scr("DP-2"), "selected", "eDP-1", "", ["DP-1"]))
})

let failed = 0
for (const [name, fn] of tests) {
  try { fn(); console.log("ok   " + name) } catch (e) { failed++; console.log("FAIL " + name + "\n     " + String(e.message).split("\n")[0]) }
}
process.exit(failed ? 1 : 0)
