import QtQuick
import qs.Commons
import qs.Ui

// Two side-by-side settings sliders, each bound to one key of `draft`.
Row {
  id: pair

  property var bar
  property var draft
  property string labelA: ""
  property string labelB: ""
  property string keyA: ""
  property string keyB: ""
  property real minA: -40
  property real maxA: 40
  property real minB: -40
  property real maxB: 40
  property string unitA: "px"
  property string unitB: "px"

  // updates: { key: value }; save=false while dragging, true on release.
  signal patch(var updates, bool save)

  function one(key, v, save) {
    var u = {}
    u[key] = Math.round(v)
    pair.patch(u, save)
  }

  width: parent ? parent.width : implicitWidth
  spacing: Style.spacing.md

  SettingsSlider {
    width: (parent.width - parent.spacing) / 2
    bar: pair.bar
    label: pair.labelA
    minimum: pair.minA
    maximum: pair.maxA
    step: 1
    value: pair.draft[pair.keyA]
    valueText: Math.round(pair.draft[pair.keyA]) + pair.unitA
    onMoved: function(v) { pair.one(pair.keyA, v, false) }
    onReleased: function(v) { pair.one(pair.keyA, v, true) }
  }

  SettingsSlider {
    width: (parent.width - parent.spacing) / 2
    bar: pair.bar
    label: pair.labelB
    minimum: pair.minB
    maximum: pair.maxB
    step: 1
    value: pair.draft[pair.keyB]
    valueText: Math.round(pair.draft[pair.keyB]) + pair.unitB
    onMoved: function(v) { pair.one(pair.keyB, v, false) }
    onReleased: function(v) { pair.one(pair.keyB, v, true) }
  }
}
