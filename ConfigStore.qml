import QtQuick
import qs.Commons
import "BarModel.js" as BarModel
import "SectionsModel.js" as SectionsModel
import "ThemeLayoutModel.js" as ThemeLayoutModel

// The bar's config edits, from the moment they show to the moment shell.json
// has them. Omarchy handles a config write by re-registering every bar widget,
// once for the write and again when it reloads the file, which can block the
// whole shell for hundreds of milliseconds. So each edit is applied at once to
// a copy of the host's config, exactly as the host applies a bar's edit (to a
// copy of the bar subtree), shown as the bar's config, and queued; a quiet
// moment then writes the queue as one config change: no gesture under way
// (`settled`) and the user away from the bar (`idle`), or, still at the bar,
// `idleWait` after the last edit.
//
// The bar's `barConfig` has two writers: the host, which assigns the config it
// holds, and this store, which shows the host's config with the queued edits
// on top (`show`). Every assignment the bar sees goes through `delivered()`:
// one from the host is healed (`heal`, HealModel) and, while edits wait, kept
// as the new base with the edits shown on top of it again.
//
// Edits run again on the host's config, so they must capture plain values,
// never live slot state, and must not invent values: what they need is
// decided once, before the edit is queued (the heal's new instance ids).
// An edit that throws is dropped with a warning, so it cannot block the rest.
//
// A theme can arrange the bar itself. Each config from the host is read for
// that before it shows, and each write reads the saved config the same way and
// writes it back after (ThemeLayoutModel), so an edit sees one layout and the
// groups made on it.
//
// Writes go through the shell only while its config names Powerbar as the bar
// (BarModel.ownsBarConfig): Omarchy saves its whole config with every write,
// and when it could not read shell.json it holds its defaults, which name no
// bar; a write then would save them over the user's file (INTEG-144).
QtObject {
  id: store

  property var shell: null
  property string barId: ""
  // The config the bar shows now (its barConfig).
  property var shown: ({})
  // No drag, glide or bar move under way: the queue may be written.
  property bool settled: true
  // The pointer and the keys are away from the bar: a write's stall goes
  // unseen. Not idle only delays the write, up to idleWait after the last edit.
  property bool idle: true
  property int delay: 300
  property int idleWait: 20000
  property real lastEdit: 0
  // Written `delay` after the moment comes, not at the next retry.
  onSettledChanged: if (settled && pending) flushDelay.restart()
  onIdleChanged: if (idle && pending) flushDelay.restart()

  // Ask the bar to show a config; the assignment comes back through delivered().
  signal show(var config)
  // The queue was not saved; the bar shows the host's config again.
  signal failed()

  // function(bar): the edit that heals a config from the host (the config the
  // bar would show: the host's with the queued edits on top), or null.
  property var heal: null

  // function(): what the disk says of the theme (ThemeLayoutModel.onDisk).
  property var themeOf: null
  // The theme whose layout the bar shows, "" for the user's own.
  property string layoutOwner: ""
  property var lastRead: ({ owner: "", widgets: "" })
  // Reads a bar config for the theme, in place: each one, and the shell's own
  // at each write, is asked whose layout it holds (ThemeLayoutModel.ownerOf).
  function readLayout(bar) {
    var disk = typeof themeOf === "function" ? themeOf() : ThemeLayoutModel.onDisk()
    var owner = ThemeLayoutModel.ownerOf(bar.layout, disk, lastRead)
    lastRead = { owner: owner, widgets: ThemeLayoutModel.widgetsOf(bar.layout) }
    return ThemeLayoutModel.read(bar, owner, disk.dock)
  }
  // The groups made on another layout than the one shown.
  property var groupsAside: []
  function readConfig(config) {
    var bar = JSON.parse(JSON.stringify(Util.isPlainObject(config) ? config : {}))
    var memo = readLayout(bar)
    layoutOwner = memo.owner
    groupsAside = memo.aside.map(function(entry) { return entry.group })
    return bar
  }

  // The queue: { run: the mutator, owner: whose layout it was made on }. An
  // edit never runs on another layout, whose widgets and groups it would miss.
  property var edits: []
  // The host's config under the queued edits: a failed write restores it.
  property var host: null
  readonly property bool pending: edits.length > 0
  property bool applying: false

  property Timer flushDelay: Timer {
    interval: store.delay
    onTriggered: {
      if (store.settled && (store.idle || Date.now() - store.lastEdit >= store.idleWait)) store.flush()
      else restart()
    }
  }

  function shellCanWrite() { return !!shell && typeof shell.mutateShellConfig === "function" }
  // Edits run on the five zone lists (SectionsModel): each write reads the
  // saved layout into them first, and writes them back in the shape this
  // Omarchy keeps.
  function mutate(mutator) {
    var six = SectionsModel.sixSections(Util.barSections)
    return shell.mutateShellConfig(function(config) {
      if (!Util.isPlainObject(config.bar)) return mutator(config, "")
      SectionsModel.read(config.bar)
      var memo = readLayout(config.bar)
      try { mutator(config, memo.owner) } finally {
        ThemeLayoutModel.write(config.bar, memo)
        lastRead = { owner: memo.owner, widgets: ThemeLayoutModel.widgetsOf(config.bar.layout) }
        SectionsModel.write(config.bar, six)
      }
    })
  }
  function canWrite() { return !retired && shellCanWrite() && BarModel.ownsBarConfig(pending ? host : shown, barId) }

  // The bar is going away (its Component.onDestruction): what is queued is
  // saved now, and nothing is written after, whatever still runs late.
  property bool retired: false
  function retire() {
    flush()
    retired = true
  }

  // Queue an edit and show it at once. False when it cannot be written, or
  // when it threw on the host's config.
  function write(mutator) {
    if (typeof mutator !== "function" || !canWrite()) return false
    if (!pending) host = shown
    queue(mutator)
    showEdits()
    return edits.some(function(edit) { return edit.run === mutator })
  }
  function queue(mutator) {
    edits = edits.concat([{ run: mutator, owner: layoutOwner }])
    lastEdit = Date.now()
    flushDelay.restart()
  }

  // Every assignment to the bar's config. True when it came from the host and
  // the store shows it itself, healed or with queued edits on top: the bar
  // should not treat it as a new config. A config the store shows (its edits,
  // or the host's again after a failed write) is not healed, so a write the
  // shell refuses is not tried again on the config it failed on.
  function delivered(config) {
    if (applying) return false
    var given = JSON.stringify(config)
    config = readConfig(config)
    if (pending) edits = editsOn(layoutOwner, edits)
    var mend = !retired && shellCanWrite() && BarModel.ownsBarConfig(config, barId) ? healFor(config) : null
    if (!pending && !mend && JSON.stringify(config) === given) return false
    host = config
    if (mend) queue(mend)
    showEdits()
    return true
  }

  // The edits made on `owner`'s layout; the others go.
  function editsOn(owner, list) {
    var mine = list.filter(function(edit) { return edit.owner === owner })
    if (mine.length < list.length)
      console.warn("powerbar: the theme's bar layout changed before " + (list.length - mine.length) + " config change(s) were saved; dropped")
    return mine
  }

  // Each edit on the config, dropping (and naming) any that throws.
  function runEdits(list, config) {
    var kept = []
    for (var edit of list) {
      try {
        edit.run(config)
        kept.push(edit)
      } catch (error) {
        console.warn("powerbar: a config change failed and was dropped: " + error)
      }
    }
    return kept
  }

  // The heal for a config from the host, decided on what the bar would show.
  // One that throws heals nothing: the config still shows.
  function healFor(config) {
    if (typeof heal !== "function") return null
    try {
      return heal(withEdits(config).bar)
    } catch (error) {
      console.warn("powerbar: the config could not be healed: " + error)
      return null
    }
  }

  // A copy of a config with every queued edit applied: { bar, kept }.
  function withEdits(config) {
    var scoped = { bar: JSON.parse(JSON.stringify(Util.isPlainObject(config) ? config : {})) }
    scoped.kept = runEdits(edits, scoped)
    return scoped
  }

  // The host's config with every queued edit applied, shown as the bar's config.
  function showEdits() {
    var scoped = withEdits(host)
    if (scoped.kept.length !== edits.length) edits = scoped.kept
    if (!Util.isPlainObject(scoped.bar)) return
    showConfig(scoped.bar)
  }

  function showConfig(config) {
    applying = true
    try { show(config) } finally { applying = false }
  }

  function flush() {
    flushDelay.stop()
    var queued = edits, restore = host
    if (!queued.length) return
    edits = []
    host = null
    if (!BarModel.ownsBarConfig(restore, barId)) {
      console.warn("powerbar: the shell's config no longer names Powerbar as the bar; " + queued.length + " change(s) not saved")
      showConfig(restore)
      failed()
      return
    }
    var saved = !retired && shellCanWrite() && mutate(function(config, owner) { runEdits(editsOn(owner, queued), config) }) !== false
    if (!saved) {
      console.warn("powerbar: the shell did not save " + queued.length + " change(s) to shell.json; the bar shows the saved config again")
      showConfig(restore)
      failed()
    }
  }
}
