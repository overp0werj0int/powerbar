import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import QtQml.Models as Models
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "MotionModel.js" as MotionModel

// Shared theme chrome; dimensions follow the rendered zone, including drawers.
// The yield fade (layout-zones.md): a widget, island or button making room
// fades out at once and fast, and comes back after a pause, once the
// moment's zone has shrunk (MotionModel). leaving: fading out now; outMs:
// how fast it goes (a yield, or a fold's FOLD_OUT_MS).
SequentialAnimation {
  property bool leaving: false
  property int outMs: MotionModel.GIVE_WAY_MS
  PauseAnimation { duration: leaving ? 0 : MotionModel.YIELD_PAUSE_MS }
  NumberAnimation { duration: leaving ? outMs : MotionModel.YIELD_BACK_MS; easing.type: Easing.OutCubic }
}
