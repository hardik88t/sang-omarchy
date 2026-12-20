import QtQuick
import qs.Commons

// Text that never reads markup: room names and titles come from other people.
Text {
  textFormat: Text.PlainText
  font.family: Style.font.family
  font.pixelSize: Style.font.body
  elide: Text.ElideRight
  wrapMode: Text.NoWrap
}
