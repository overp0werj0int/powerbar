import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// A key legend, as printed on a keycap: the theme's own button where it draws
// one (Skin).
SkinSurface {
  id: cap
  property string text: ""
  property color foreground: Commons.Color.popups.text
  implicitWidth: Math.max(implicitHeight, label.implicitWidth + 2 * Gap.s)
  // From the font, not the text: arrows come from a fallback font with a
  // taller line, and caps of one row must share one height.
  implicitHeight: Math.ceil(metrics.height) + 2 * Gap.xxs
  radius: Round.small
  color: Qt.alpha(foreground, Skin.carved ? 0 : 0.07)
  themeFill: Skin.fill("normal")
  borderSpec: Skin.drawn ? Border.controlSpec("normal", foreground, Commons.Color.accent) : Border.flat(Qt.alpha(foreground, 0.22), 1)
  Accessible.ignored: true
  FontMetrics { id: metrics; font: label.font }
  GrayText {
    id: label
    // On the font's baseline, centred as the font's line would be: a fallback
    // glyph's taller line would lift the text off its neighbours' baseline.
    anchors.horizontalCenter: parent.horizontalCenter
    y: Math.round((cap.height - metrics.height) / 2 + metrics.ascent - baselineOffset)
    text: cap.text
    textFormat: Text.PlainText
    color: cap.foreground
    font.family: Style.font.family
    font.pixelSize: Style.font.caption
    font.bold: true
  }
}
