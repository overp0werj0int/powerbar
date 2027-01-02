pragma Singleton
import QtQuick
import Quickshell
import qs.Commons
import qs.Commons as Commons

// The type of every Preferences page (docs/design/preferences-design-system.md,
// PREFS-133): four sizes on Omarchy's body size × φ^(n/3), three tiers of
// the text colour on powers of 1/√φ, and every line round(size × φ) tall.
// A label names a control or a thing; a caption explains, counts or hints.
// Shadows are black at the alphas of the design doc's section 15.
Singleton {
  // n = 3, 1, 0, -1: 19, 14, 12, 10 at the default size.
  readonly property int page: Style.fontPx(1.618)
  readonly property int section: Style.font.title
  readonly property int label: Style.font.body
  readonly property int caption: Style.font.caption
  // Primary is 1; secondary 1/√φ (6.1 : 1 on Cumulus); disabled 1/φ².
  readonly property real secondary: 0.786
  readonly property real disabled: 0.382
  readonly property color text: Commons.Color.popups.text

  function tint(tier) {
    return Qt.alpha(text, tier);
  }
  function line(size) {
    return Math.round(size * 1.618);
  }
  // Under a raised chip, a control or the inspector.
  function band(light) {
    return Qt.rgba(0, 0, 0, light ? 0.2 : 0.3);
  }
  // A layer slab's edge.
  function slabEdge(light) {
    return Qt.rgba(0, 0, 0, light ? 0.3 : 0.45);
  }
  // How far down text goes in its line: a fixed line sets its glyphs at the
  // top. Half the extra room, by JetBrains Mono's proportions, which most
  // fonts are near; a font far from them (a theme's own) by where its
  // capitals are.
  function drop(size) {
    var room = Math.max(0, Math.round((line(size) - size * 1.32) / 2));
    var caps = Math.round((line(size) - capTop * size) / 2 - (ascent - capTop) * size);
    return Math.abs(caps - room) >= 2 ? caps : room;
  }
  readonly property real ascent: fontMetrics.ascent / 100
  readonly property real capTop: -capMetrics.tightBoundingRect.y / 100
  FontMetrics {
    id: fontMetrics
    font.family: Style.font.family
    font.pixelSize: 100
  }
  TextMetrics {
    id: capMetrics
    font: fontMetrics.font
    text: "H"
  }
  function size(role) {
    return role === "page" ? page : role === "section" ? section : role === "caption" ? caption : label;
  }
}
