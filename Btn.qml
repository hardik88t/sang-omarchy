import QtQuick
import QtQuick.Controls
import qs.Commons
import qs.Commons as Commons

// A small button for the card: an icon, a label, or both.
Rectangle {
  id: btn
  property var w
  property string icon: ""
  property string label: ""
  property string hint: ""
  property bool lit: false
  property bool big: false
  property bool enabledState: true
  signal clicked()
  implicitWidth: row.implicitWidth + Style.space(big ? 20 : 14)
  implicitHeight: row.implicitHeight + Style.space(big ? 12 : 8)
  radius: Style.space(7)
  opacity: enabledState ? 1 : 0.4
  color: lit ? Util.alpha(w.accent, 0.22)
    : mouse.containsMouse && enabledState ? Util.alpha(w.cardText, 0.12) : Util.alpha(w.cardText, 0.05)
  border.width: 1
  border.color: lit ? w.accent : Util.alpha(w.cardText, mouse.containsMouse && enabledState ? 0.35 : 0.14)
  Behavior on color { ColorAnimation { duration: Style.duration(120) } }

  Row {
    id: row
    anchors.centerIn: parent
    spacing: Style.space(6)
    PlainLabel {
      visible: btn.icon !== ""
      anchors.verticalCenter: parent.verticalCenter
      text: btn.icon
      color: btn.lit ? btn.w.accent : btn.w.cardText
      font.family: btn.w.fontFamily
      font.pixelSize: btn.big ? Style.font.subtitle : Style.font.body
      elide: Text.ElideNone
    }
    PlainLabel {
      visible: btn.label !== ""
      anchors.verticalCenter: parent.verticalCenter
      text: btn.label
      color: btn.lit ? btn.w.accent : btn.w.cardText
      font.pixelSize: Style.font.bodySmall
      elide: Text.ElideNone
    }
  }
  MouseArea {
    id: mouse
    anchors.fill: parent
    hoverEnabled: true
    enabled: btn.enabledState
    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
    onClicked: btn.clicked()
  }
  ToolTip.visible: btn.hint !== "" && mouse.containsMouse
  ToolTip.delay: 400
  ToolTip.text: btn.hint
}
