import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.Commons
import qs.Ui
import "ClockModel.js" as Clock
import "PluginConfig.js" as Config

Item {
  id: root

  property var shell: null
  property var manifest: null

  readonly property string pluginId: manifest && manifest.id ? manifest.id : "mash2rafi.kronos"
  readonly property var pluginEntry: liveConfig.entry || Config.entryOrDefault(shell, root.pluginId)
  readonly property var cfg: Clock.readSettings(root.pluginEntry)

  ShellConfigWatcher {
    id: liveConfig
    pluginId: root.pluginId
  }
  readonly property var pos: Clock.parsePosition(root.cfg.position)

  // Built-in panel for the primary/external screen modes, found from monitor
  // names Quickshell already tracks (no external command). Hyprland's list
  // also covers a disabled built-in panel (lid closed), like `hyprctl monitors all`.
  readonly property string internalMonitorName: Clock.internalMonitorName(
    Quickshell.screens.map(function(s) { return s.name })
      .concat(Hyprland.monitors.values.map(function(m) { return m.name }))
  )
  readonly property string focusedMonitorName: Hyprland.focusedMonitor
    ? String(Hyprland.focusedMonitor.name || "")
    : ""

  readonly property string barPos: Clock.barPosition(shell)
  readonly property bool barVertical: Clock.barIsVertical(root.barPos, shell)
  readonly property int barClearance: Math.round(
    (root.barVertical ? Style.bar.sizeVertical : Style.bar.sizeHorizontal) + 14
  )
  readonly property var clockInsets: Clock.edgeInsets(
    root.cfg.position, root.barPos, root.barClearance, root.cfg.barPadding
  )

  function shouldShowOnScreen(screen) {
    return Clock.shouldShowOnScreen(
      screen,
      root.cfg.screenMode,
      root.internalMonitorName,
      root.focusedMonitorName,
      root.cfg.selectedMonitors
    )
  }

  function scaleForScreen(screenHeight) {
    return Clock.perMonitorScaleFactor(
      root.cfg.scale,
      screenHeight,
      root.cfg.perMonitorScale,
      root.cfg.scaleReferenceHeight
    )
  }

  function openSettings() {
    if (root.shell && typeof root.shell.summon === "function")
      root.shell.summon(root.pluginId, "{}")
  }

  Variants {
    model: Quickshell.screens

    PanelWindow {
      id: panel
      required property var modelData

      readonly property bool screenActive: Clock.screenReady(modelData)
      readonly property var hyprMonitor: Hyprland.monitorFor(modelData)
      readonly property real screenRefreshRate: Clock.refreshRateForMonitor(hyprMonitor)
      readonly property bool clockVisible: screenActive
        && root.cfg.clockEnabled !== false
        && root.shouldShowOnScreen(modelData)

      // The layer surface is only the clock plus its click padding and the
      // compositor places it via anchors + margins, so a ring tick no longer
      // repaints and recomposites a full-screen surface. Padding shrinks
      // against an anchored edge instead of letting a margin go negative, and
      // the surface never exceeds the output.
      readonly property real hitPadX: Math.max(Style.space(28), (Style.space(180) - clockFace.implicitWidth) / 2)
      readonly property real hitPadY: Math.max(Style.space(28), (Style.space(180) - clockFace.implicitHeight) / 2)
      readonly property real edgeTop: root.cfg.margin + root.clockInsets.top
      readonly property real edgeBottom: root.cfg.margin + root.clockInsets.bottom
      readonly property real edgeLeft: root.cfg.margin + root.clockInsets.left
      readonly property real edgeRight: root.cfg.margin + root.clockInsets.right
      readonly property bool anchorTop: root.pos.verticalAlign === "top"
      readonly property bool anchorBottom: root.pos.verticalAlign === "bottom"
      readonly property bool anchorLeft: root.pos.edgeSide === "left"
      readonly property bool anchorRight: root.pos.edgeSide === "right"
      readonly property real padTop: panel.anchorTop ? Math.min(panel.hitPadY, panel.edgeTop) : panel.hitPadY
      readonly property real padBottom: panel.anchorBottom ? Math.min(panel.hitPadY, panel.edgeBottom) : panel.hitPadY
      readonly property real padLeft: panel.anchorLeft ? Math.min(panel.hitPadX, panel.edgeLeft) : panel.hitPadX
      readonly property real padRight: panel.anchorRight ? Math.min(panel.hitPadX, panel.edgeRight) : panel.hitPadX

      screen: modelData
      visible: clockVisible
      // Unanchored axes are centred by the compositor (middle / center positions).
      anchors {
        top: panel.anchorTop
        bottom: panel.anchorBottom
        left: panel.anchorLeft
        right: panel.anchorRight
      }
      margins {
        top: panel.anchorTop ? panel.edgeTop - panel.padTop : 0
        bottom: panel.anchorBottom ? panel.edgeBottom - panel.padBottom : 0
        left: panel.anchorLeft ? panel.edgeLeft - panel.padLeft : 0
        right: panel.anchorRight ? panel.edgeRight - panel.padRight : 0
      }
      implicitWidth: Math.min(modelData.width,
        Math.ceil(clockFace.implicitWidth + panel.padLeft + panel.padRight))
      implicitHeight: Math.min(modelData.height,
        Math.ceil(clockFace.implicitHeight + panel.padTop + panel.padBottom))
      color: "transparent"
      updatesEnabled: clockVisible

      // The compositor closes this surface when its output is unplugged;
      // map it again on the next turn so it lands on a live output.
      onClosed: Qt.callLater(function() {
        if (panel.clockVisible) { panel.visible = false; panel.visible = true }
      })

      WlrLayershell.namespace: "MASH2RAFI-kronos"
      WlrLayershell.layer: WlrLayer.Bottom
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
      exclusionMode: ExclusionMode.Ignore

      Item {
        id: clockHost
        visible: panel.clockVisible
        width: clockFace.implicitWidth
        height: clockFace.implicitHeight

        // Measured from the anchored edge, clamped when the clock exceeds the
        // output-capped surface.
        readonly property var compactPos: Clock.clampPlacement(
          panel.anchorRight ? panel.width - panel.padRight - clockHost.width
            : (panel.anchorLeft ? panel.padLeft : (panel.width - clockHost.width) / 2),
          panel.anchorBottom ? panel.height - panel.padBottom - clockHost.height
            : (panel.anchorTop ? panel.padTop : (panel.height - clockHost.height) / 2),
          clockHost.width, clockHost.height, panel.width, panel.height)
        x: clockHost.compactPos.x
        y: clockHost.compactPos.y

        ClockFace {
          id: clockFace
          width: clockFace.implicitWidth
          height: clockFace.implicitHeight
          active: panel.clockVisible
          // Sized from the output: the surface is only as big as the clock.
          availableWidth: modelData.width
          availableHeight: modelData.height
          screenMargin: root.cfg.margin
          screenInsets: root.clockInsets
          scaleFactor: root.scaleForScreen(modelData.height)
          hourScaleFactor: root.cfg.hourScale
          dateScaleFactor: root.cfg.dateScale
          ringLabelScaleFactor: root.cfg.ringLabelScale
          minuteCapsuleScaleFactor: root.cfg.minuteCapsuleScale
          secondCapsuleScaleFactor: root.cfg.secondCapsuleScale
          screenRefreshRate: panel.screenRefreshRate
          position: root.cfg.position
          use24h: root.cfg.use24h
          showSeconds: root.cfg.showSeconds
          lowPower: root.cfg.lowPower
          renderer: root.cfg.renderer
          showDate: root.cfg.showDate
          accentMode: root.cfg.accentMode
          clockFont: root.cfg.clockFont
          labelFont: root.cfg.labelFont
          centerLayout: root.cfg.centerLayout
          ringDiameter: root.cfg.ringDiameter
          ringGap: root.cfg.ringGap
          ringArcDegrees: root.cfg.ringArcDegrees
          ringTransparency: root.cfg.ringTransparency
          hourColor: root.cfg.hourColor
          dateColor: root.cfg.dateColor
          minuteCapsuleColor: root.cfg.minuteCapsuleColor
          secondCapsuleColor: root.cfg.secondCapsuleColor
          minuteRingColor: root.cfg.minuteRingColor
          secondRingColor: root.cfg.secondRingColor
          ringLabelColor: root.cfg.ringLabelColor
          hourFont: root.cfg.hourFont
          dateFont: root.cfg.dateFont
          minuteCapsuleFont: root.cfg.minuteCapsuleFont
          secondCapsuleFont: root.cfg.secondCapsuleFont
          showHour: root.cfg.showHour
          showMinuteCapsule: root.cfg.showMinuteCapsule
          showSecondCapsule: root.cfg.showSecondCapsule
          showRingLabels: root.cfg.showRingLabels
          showRings: root.cfg.showRings
          hourOffsetX: root.cfg.hourOffsetX
          hourOffsetY: root.cfg.hourOffsetY
          dateOffsetX: root.cfg.dateOffsetX
          dateOffsetY: root.cfg.dateOffsetY
          minuteCapsuleAngleOffset: root.cfg.minuteCapsuleAngleOffset
          secondCapsuleAngleOffset: root.cfg.secondCapsuleAngleOffset
          minuteCapsuleRadiusOffset: root.cfg.minuteCapsuleRadiusOffset
          secondCapsuleRadiusOffset: root.cfg.secondCapsuleRadiusOffset
          ringRotationOffset: root.cfg.ringRotationOffset
        }

        // Larger hit target — the clock chrome is often small (corners, minimal layout).
        MouseArea {
          z: 20
          // The whole surface is the hit target (it is the padded clock).
          width: panel.width
          height: panel.height
          x: -clockHost.x
          y: -clockHost.y
          acceptedButtons: Qt.RightButton | Qt.LeftButton
          hoverEnabled: false
          onClicked: function(mouse) {
            if (mouse.button === Qt.RightButton)
              root.openSettings()
          }
          onDoubleClicked: root.openSettings()
        }
      }
    }
  }
}
