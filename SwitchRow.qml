import QtQuick
import qs.Commons
import qs.Commons as Commons

// One switch in the card: an icon, a title and a line under it, and a pill
// that shows plainly whether it's on. The whole row is the click target.
Rectangle {
  id: row
  property var w
  property string icon: ""
  property string title: ""
  property string sub: ""
  property bool on: false
  property bool warn: false          // on means something to watch (Funnel)
  property bool enabledState: true
  signal toggled()

  width: parent ? parent.width : 0
  implicitHeight: Math.max(text.implicitHeight, pill.height) + Style.space(12)
  radius: Style.space(8)
  opacity: enabledState ? 1 : 0.45
  readonly property color tone: warn && on ? Commons.Color.urgent : w.accent
  color: warn && on ? Util.alpha(Commons.Color.urgent, 0.14)
    : mouse.containsMouse && enabledState ? Util.alpha(w.cardText, 0.08) : "transparent"
  Behavior on color { ColorAnimation { duration: Style.duration(120) } }

  PlainLabel {
    id: glyph
    anchors.left: parent.left
    anchors.leftMargin: Style.space(8)
    anchors.verticalCenter: parent.verticalCenter
    width: Style.space(22)
    text: row.icon
    color: row.on ? row.tone : row.w.cardDim
    font.family: row.w.fontFamily
    elide: Text.ElideNone
  }
  Column {
    id: text
    anchors.left: glyph.right
    anchors.right: pill.left
    anchors.leftMargin: Style.space(6)
    anchors.rightMargin: Style.space(10)
    anchors.verticalCenter: parent.verticalCenter
    PlainLabel { width: parent.width; text: row.title; color: row.warn && row.on ? Commons.Color.urgent : row.w.cardText; font.bold: row.warn && row.on }
    PlainLabel {
      width: parent.width
      visible: row.sub !== ""
      text: row.sub
      color: row.w.cardDim
      font.pixelSize: Style.font.bodySmall
      wrapMode: Text.Wrap
      elide: Text.ElideNone
    }
  }
  // The pill: filled and knob right when on.
  Rectangle {
    id: pill
    anchors.right: parent.right
    anchors.rightMargin: Style.space(8)
    anchors.verticalCenter: parent.verticalCenter
    width: Style.space(34)
    height: Style.space(18)
    radius: height / 2
    color: row.on ? row.tone : Util.alpha(row.w.cardText, 0.15)
    Behavior on color { ColorAnimation { duration: Style.duration(150) } }
    Rectangle {
      width: parent.height - Style.space(4)
      height: width
      radius: width / 2
      y: Style.space(2)
      x: row.on ? parent.width - width - Style.space(2) : Style.space(2)
      color: row.on ? Commons.Color.background : row.w.cardText
      Behavior on x { NumberAnimation { duration: Style.duration(150); easing.type: Easing.OutCubic } }
    }
  }
  MouseArea {
    id: mouse
    anchors.fill: parent
    hoverEnabled: true
    enabled: row.enabledState
    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
    onClicked: row.toggled()
  }
}
