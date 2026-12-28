import QtQuick
import qs.Commons
import qs.Ui

// Keep Qt's individual corner radii on surfaces that meet another shape.
Rectangle {
  id: surface

  property var borderSpec: Border.none()

  border.color: Border.canUseNative(borderSpec) ? Border.color(borderSpec) : "transparent"
  border.width: Border.canUseNative(borderSpec) ? Border.uniformWidth(borderSpec) : 0

  Loader {
    anchors.fill: parent
    active: Border.needsOverlay(surface.borderSpec)

    sourceComponent: BorderOverlay {
      radius: surface.radius
      borderSpec: surface.borderSpec
    }
  }
}
