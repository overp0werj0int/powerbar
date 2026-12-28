import QtQuick
import QtQuick.Layouts
import qs.Commons

// Rows side by side on a wide strip (DeskStrip; docs/behavior/preferences.md
// PREFS-135), sharing its width: one control on the desk with a stop per
// row, as a row of chips has a stop per chip, so h/l walk them and j/k leave.
RowLayout {
  id: line
  readonly property var rows: {
    var out = [];
    for (var i = 0; i < children.length; i++)
      if (children[i].deskStops !== undefined && children[i].visible)
        out.push(children[i]);
    return out;
  }
  readonly property int deskStops: rows.length
  readonly property int deskHome: 0
  readonly property int deskStop: Math.max(0, rows.findIndex(function (row) {
    return row.activeFocus;
  }))
  readonly property var keyHints: rows.length ? rows[deskStop].keyHints : []
  function deskFocus(stop, reason) {
    if (rows[stop])
      rows[stop].deskFocus(0, reason);
  }
  Layout.fillWidth: true
  uniformCellSizes: true
  spacing: Gap.xl
}
