import QtQuick
import qs.Ui

// A kit surface that takes the theme's own fill and lines (Skin) where this
// Omarchy can draw them; an older one has no such properties and keeps the
// colour.
BorderSurface {
  id: surface
  property var themeFill: null
  property var themeLines: null
  Component.onCompleted: {
    if ("fillGradient" in surface) surface.fillGradient = Qt.binding(() => surface.themeFill);
    if ("texture" in surface) surface.texture = Qt.binding(() => surface.themeLines);
  }
}
