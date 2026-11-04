import QtQuick
import QtQuick.Layouts
import qs.Commons
import qs.Commons as Commons

// The Behavior page (docs/behavior/preferences.md PREFS-131): how the bar
// comes and goes, where on-demand widgets show, and its keyboard, as three
// strips of rows on a desk (DeskPage). Every control is a row, so h/l go to
// the same row of the next strip. While the Notch style draws, In a drawer
// and On a shelf give way (PREFS-96).
DeskPage {
  id: behavior
  // Where the first start's notification and the keyboard mode's opener put
  // the cursor (KEYS-66, KEYS-84).
  readonly property Item keyboardRow: barKeysRow
  pageLines: [
    {
      keys: "space",
      label: "Turn it on, or choose it"
    },
    {
      keys: "enter",
      label: "Record the shortcut"
    }
  ]

  // l each side of it (PREFS-133), in a body m apart.
  component Hairline: Rectangle {
    Layout.fillWidth: true
    Layout.topMargin: Gap.l - Gap.m
    Layout.bottomMargin: Gap.l - Gap.m
    implicitHeight: 1
    color: Qt.alpha(Commons.Color.popups.text, 0.12)
  }
  component DeskShortcut: DeskShortcutRow {
    store: behavior.preferences.shortcuts
    suggested: behavior.preferences.shortcuts.suggested(target)
  }

  // ---------------------------------------------------- 1 Comes and goes
  DeskStrip {
    title: "Comes and goes"
    caption: "When the bar shows itself."
    DeskRow {
      label: "Autohide"
      caption: "The bar slides away; the pointer at the edge, or the keyboard, brings it back."
      checked: behavior.preferences.options.autoHide
      onActivated: behavior.preferences.setOption("powerbarAutoHide", !checked)
    }
    // Peeks on an autohidden bar and on one switched off (Super+Shift+Space),
    // so it holds whether Autohide is on.
    DeskRow {
      label: "Show on widget activity"
      caption: "A hidden bar peeks for a moment when a widget changes, with that widget lit."
      checked: behavior.preferences.options.autoHideActivity
      onActivated: behavior.preferences.setOption("powerbarAutoHideActivity", !checked)
    }
  }

  // --------------------------------------------------------- 2 On demand
  // The notch has no drawers: there the choice is the bar or a menu, and a
  // saved drawer shows as the bar.
  DeskStrip {
    id: onDemand
    readonly property string shown: behavior.preferences.notchMode && behavior.preferences.options.onDemand !== "menu" ? "inline" : behavior.preferences.options.onDemand
    title: "On demand"
    caption: "Widgets behind a zone's dots. Where they show when asked."
    DeskPickGroup {
      DeskRow {
        visible: !behavior.preferences.notchMode
        pick: true
        label: "In a drawer"
        caption: "Hovering a zone's dots opens a drawer under the bar."
        checked: onDemand.shown === "drawer"
        onActivated: behavior.preferences.setOption("powerbarOnDemand", "drawer")
      }
      DeskRow {
        visible: !behavior.preferences.notchMode
        pick: true
        label: "On a shelf"
        caption: "Hovering a zone's dots pulls a shelf out of the bar, joined to it."
        checked: onDemand.shown === "shelf"
        onActivated: behavior.preferences.setOption("powerbarOnDemand", "shelf")
      }
      DeskRow {
        pick: true
        label: "In the bar"
        caption: "The dots expand into the bar, in place."
        checked: onDemand.shown === "inline"
        onActivated: behavior.preferences.setOption("powerbarOnDemand", "inline")
      }
      DeskRow {
        pick: true
        label: "In a menu"
        caption: "The dots open a menu of them, groups as submenus."
        checked: onDemand.shown === "menu"
        onActivated: behavior.preferences.setOption("powerbarOnDemand", "menu")
      }
    }
  }

  // ---------------------------------------------------------- 3 Keyboard
  // The keyboard mode (docs/behavior/keyboard.md): its shortcuts (offered,
  // never bound until taken here; KEYS-84) and its strip of keys.
  DeskStrip {
    title: "Keyboard"
    caption: "Shortcuts bound in Hyprland. Enter on a row records a new one."
    DeskShortcut {
      id: barKeysRow
      label: "Bar keyboard"
      caption: "h l walk the bar, Enter opens, Shift drags"
      target: "bar:keys"
    }
    DeskShortcut {
      label: "Bar search"
      caption: "Type a widget's name to reach it"
      target: "bar:search"
    }
    Hairline {}
    DeskRow {
      label: "Key legend"
      caption: "The keys for the focused thing, shown along the bottom."
      checked: behavior.preferences.options.keyLegend
      onActivated: behavior.preferences.setOption("powerbarKeyLegend", !checked)
    }
  }
}
