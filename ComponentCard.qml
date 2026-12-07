import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// Bordered card with a section header; children stack inside it.
Rectangle {
  id: card

  property string title: ""
  default property alias content: column.data

  width: parent ? parent.width : implicitWidth
  height: column.implicitHeight + Style.spacing.panelPadding * 2
  radius: Style.cornerRadius
  color: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.04)
  border.color: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.12)
  border.width: Math.max(1, Style.space(1))

  Column {
    id: column
    x: Style.spacing.panelPadding
    y: Style.spacing.panelPadding
    width: parent.width - Style.spacing.panelPadding * 2
    spacing: Style.spacing.md

    PanelSectionHeader { width: parent.width; text: card.title }
  }
}
