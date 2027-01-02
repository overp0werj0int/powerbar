pragma Singleton
import QtQuick
import Quickshell
import qs.Commons
import qs.Commons as Commons
import "AppearanceModel.js" as AppearanceModel

// What a theme draws its cards and controls with, for every Preferences page
// (docs/design/preferences-design-system.md, PREFS-136): its card's frame,
// edge and lines on the sheet, its button's edge and fill on what can be
// pressed or carried, its field's on what is typed or slid in. A theme that
// only brings colours has none of these and keeps the pages' own quiet
// surfaces, which are the fallbacks here.
Singleton {
  id: skin
  readonly property color text: Commons.Color.popups.text
  readonly property color page: Qt.rgba(Commons.Color.popups.background.r, Commons.Color.popups.background.g, Commons.Color.popups.background.b, 1)

  // The accent as a mark on the page: the current tab, a pick, a landing
  // place. Some themes' accent is made for their bar and barely shows on
  // their cards; the selected colour, then the text's, stands in.
  readonly property color mark: {
    var chosen = Style.selectedStateColor(text, Commons.Color.accent);
    return shows(Commons.Color.accent) ? Commons.Color.accent : shows(chosen) ? chosen : text;
  }
  function shows(color) {
    return AppearanceModel.contrast(color, page) >= 2;
  }

  // The sheet, as Omarchy's own popup card.
  readonly property var card: Border.surfaceSpec("popups", "border", Commons.Color.popups.border, 1)
  readonly property var cardFill: solid(Commons.Color.popups.backgroundGradient)
  readonly property var cardLines: typeof Border.texture === "function" ? Border.texture("popups") : null

  // A button at rest. `carved` has a bevel; `drawn` is any button the theme
  // gives more than Omarchy's hairline.
  readonly property var button: Border.controlSpec("normal", text, Commons.Color.accent)
  readonly property bool carved: bevelled(button)
  readonly property bool drawn: carved || !!fill("normal") || Border.top(button) >= 2
  // A knob is solid in the text's colour unless buttons are shaped.
  readonly property bool shaped: carved || !!fill("normal")
  readonly property bool styled: drawn || !!card.image || bevelled(card) || !!cardLines

  // Tiles, strips, the inspector and the name tip: the card's edge. A frame
  // picture is drawn for a card's size, so they take its colour as a line.
  readonly property var panel: !card.image ? card : Border.flat(card.color, Math.max(1, Border.top(button)))
  function panelSpec(faint) {
    return styled ? panel : Border.flat(Qt.alpha(text, faint), 1);
  }
  // Their fill: a tint of the text over the page. A bevel already lifts a
  // panel off the page it has the colour of.
  function panelFill(tint) {
    return carved ? page : Qt.tint(page, Qt.alpha(text, tint));
  }

  // A text field and what is sunk like one.
  readonly property bool fieldDrawn: !!String(Style.styleOverrides["field-border"] || "") && typeof Border.controlSpecOr === "function"
  readonly property var field: fieldDrawn ? Border.controlSpecOr("field", button) : Border.flat(Qt.alpha(text, 0.14), 1)
  readonly property var fieldFocus: fieldDrawn ? Border.controlSpecOr("field-focus", ring) : ring
  readonly property var ring: Border.controlSpec("focus", text, Commons.Color.accent)

  // The theme's own fill for a control's state ("normal", "hover-cursor",
  // "focus", "selected", "field"), or null. Omarchy before it had them has no
  // controlFill.
  function fill(state) {
    return typeof Commons.Color.controlFill === "function" ? Commons.Color.controlFill(state) : null;
  }
  function bevelled(spec) {
    return !!spec && !!spec.bevel && spec.bevel.length > 0;
  }
  function solid(gradient) {
    return gradient ? { colors: gradient.colors.map(c => Qt.alpha(c, 1)), angle: gradient.angle } : null;
  }
}
