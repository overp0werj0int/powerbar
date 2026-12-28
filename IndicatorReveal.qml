import QtQuick

// Omarchy r7830 moved the indicators' reveal into their widget: it opens on
// a hover zone reaching past the widget over its neighbours, and no longer
// reads the bar's centre reveal. Powerbar plans that reveal into the zone fit
// (centerRevealMoment), so it gives the reveal back to the bar: held while
// the bar holds it, and otherwise only on the widget's own box, as before.
// Older widgets have neither and read the bar themselves.
QtObject {
  id: bridge

  property Item widget: null
  property bool held: false
  readonly property bool owns: !!widget && "hoverRevealHeld" in widget && "indicatorAreaHovered" in widget
  readonly property bool ownHover: owns && (widget.indicatorAreaHovered || widget.indicatorItemHovered)

  function sync() {
    if (owns) widget.hoverRevealHeld = held || ownHover
  }

  function zone() {
    var children = widget ? widget.children : []
    for (var i = 0; i < children.length; i++)
      if (children[i].objectName === "hiddenBlockZone") return children[i]
    return null
  }

  function fitZone() {
    var item = owns ? zone() : null
    if (!item) return
    var host = widget
    item.x = 0
    item.y = 0
    item.width = Qt.binding(function() { return host.width })
    item.height = Qt.binding(function() { return host.height })
  }

  onOwnsChanged: { fitZone(); sync() }
  onHeldChanged: sync()

  // The widget lets go of its reveal a moment after its own hover ends.
  property Connections widgetChanges: Connections {
    target: bridge.owns ? bridge.widget : null
    function onHoverRevealHeldChanged() {
      if (bridge.held && !bridge.widget.hoverRevealHeld) bridge.sync()
    }
  }
}
