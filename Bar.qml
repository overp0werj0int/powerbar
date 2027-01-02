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
import "BarModel.js" as BarModel
import "BuildModel.js" as BuildModel
import "PreferencesModel.js" as PreferencesModel
import "ManagedModel.js" as ManagedModel
import "GroupsModel.js" as GroupsModel
import "HealModel.js" as HealModel
import "GroupBadgeModel.js" as GroupBadgeModel
import "AppearanceModel.js" as AppearanceModel
import "DragModel.js" as DragModel
import "HighlightModel.js" as HighlightModel
import "CellModel.js" as CellModel
import "ZoneFitModel.js" as ZoneFitModel
import "NotchModel.js" as NotchModel
import "InlineQueue.js" as InlineQueue
import "PresenceModel.js" as PresenceModel
import "RenderModel.js" as RenderModel
import "SectionsModel.js" as SectionsModel
import "ThemeLayoutModel.js" as ThemeLayoutModel
import "ZoneOrderModel.js" as ZoneOrderModel
import "GlyphModel.js" as GlyphModel
import "MotionModel.js" as MotionModel
import "FrameLogModel.js" as FrameLogModel
import "ShortcutModel.js" as ShortcutModel
import "BarKeysModel.js" as KeysModel
import "TooltipModel.js" as TooltipModel

Item {
  id: root

  Preferences { id: preferencesPane; bar: root }
  // The keyboard mode (Super+B): a cursor on the bar (BarKeys.qml).
  BarKeys { id: barKeysItem; bar: root; onActiveChanged: centerSectionRevealTimer.restart() }
  readonly property var barKeys: barKeysItem
  // The command line (omarchy-shell powerbar …), read by the IpcHandler below.
  BarCli { id: cliItem; bar: root; preferences: preferencesPane }
  // `omarchy-shell powerbar show` holds an autohidden bar out until `hide`.
  property bool cliShown: false
  onAutoHideChanged: if (!autoHide) cliShown = false
  readonly property bool preferencesOpen: preferencesPane.opened
  function showPreferences(screen) { preferencesPane.show(screen) }
  function showPreferencesKeyboard() {
    var name = focusedScreenName()
    preferencesPane.showKeyboard(Quickshell.screens.find(function(s) { return s.name === name }) || Quickshell.screens[0])
  }
  // The bar's options with their clean-config defaults (BarModel.options).
  readonly property var barOptions: BarModel.options(barConfig)
  // Omarchy's one motion switch (Hyprland's animations, `omarchy toggle
  // animations`, read into Style.reduceMotion) stops Powerbar's motion too;
  // its own Animations option is a second "off" (INTEG-21). An Omarchy
  // without reduceMotion reads as motion on.
  readonly property bool systemMotion: Style.reduceMotion !== true
  readonly property bool animationsEnabled: barOptions.animations && systemMotion
  // Hyprland's animation tree (`hyprctl -j animations`), read at start and
  // again when its config reloads: the key legend fades as the compositor
  // fades layers (MotionModel.layerFade, KEYS-32).
  property var hyprAnimations: null
  readonly property var keyStripFadeIn: MotionModel.layerFade(hyprAnimations, true)
  readonly property var keyStripFadeOut: MotionModel.layerFade(hyprAnimations, false)
  Process {
    id: hyprAnimationsProc
    running: true
    command: ["hyprctl", "-j", "animations"]
    stdout: StdioCollector {
      onStreamFinished: { try { root.hyprAnimations = JSON.parse(text) } catch (e) {} }
    }
  }
  Connections {
    target: Hyprland
    function onRawEvent(event) { if (event && String(event.name) === "configreloaded") hyprAnimationsProc.running = true }
  }
  // `powerbarFrameLog` (shell.json only): the bar's event timeline and the
  // frame timing of its motions in the shell log, for live debugging
  // (FrameLog.qml, INTEG-146). ev() names what happened; ms > 0 also times
  // the frames of the motion it starts.
  readonly property bool frameLog: barOptions.frameLog
  FrameLog { id: frameLogItem; enabled: root.frameLog }
  // `powerbarTuning` (shell.json only): the Preferences' Tuning page, the
  // development numbers behind the look, and the cache file they are kept
  // in while it is on (Tuning.qml, INTEG-155).
  Binding { target: Tuning; property: "on"; value: root.barOptions.tuning }
  function ev(kind, detail, ms) { if (frameLog) frameLogItem.ev(kind, detail, ms) }
  function motion(label, ms) { if (frameLog) frameLogItem.motion(label, ms) }
  function evCard() { return evName(tooltipTarget) + " " + JSON.stringify(String(tooltipText).split("\n")[0].slice(0, 40)) }
  function evCardMove() { if (tooltipShown && tooltipTarget) ev("card", "move " + evCard()) }
  function evName(item) { return !item ? "-" : item.isFoldHandle || item.isPrefsButton ? String(item.label || "dots") : (slotName(item) || "?") }
  Connections {
    target: root
    enabled: root.frameLog
    function onBarConfigChanged() { root.ev("config", "delivered") }
    function onPositionChanged() { root.ev("position", root.position) }
    function onBarHiddenChanged() { root.ev("hidden", root.barHidden) }
    function onBarHoverCountChanged() { if (root.barHoverCount <= 1) root.ev("hover", root.barHoverCount ? "in" : "out") }
    function onCenterSectionHoveredChanged() { root.ev("center-hover", root.centerSectionHovered ? "in" : "out") }
    function onTooltipShownChanged() { root.ev("card", root.tooltipShown ? "show " + root.evCard() : "hide", root.tooltipShown ? FrameLogModel.WATCH_MS.card : 0) }
    // Its text is set after the target: logged once both have landed.
    function onTooltipTargetChanged() { if (root.tooltipShown && root.tooltipTarget) Qt.callLater(root.evCardMove) }
    function onActivePopoutChanged() { root.ev("popout", root.activePopout ? "open" : "closed") }
    function onBarDragSourceChanged() { root.ev("drag", root.barDragSource ? "start " + root.evName(root.barDragSource) : "end", root.barDragSource ? root.dragMotionDuration : 0) }
    function onBarDragSettlingChanged() { root.ev("settle", root.barDragSettling ? "start" : "done", root.barDragSettling ? root.barDragSettleDuration : 0) }
    function onBarMoveActiveChanged() { root.ev("barmove", root.barMoveActive ? "start" : "end " + root.position, root.barMoveActive ? FrameLogModel.WATCH_MS.barmove : 0) }
    function onZoneFitReportsChanged() { root.ev("folded", JSON.stringify(root.zoneFitReports)) }
  }
  Connections {
    target: configStore
    enabled: root.frameLog
    function onPendingChanged() { root.ev("config", configStore.pending ? "queued" : "written") }
  }
  onBarInUseChanged: ev("in-use", barInUse ? "yes" : "no")
  Connections {
    target: barKeysItem
    enabled: root.frameLog
    // Coming on is watched as a motion (the strip fading in), so its run
    // starts with the mode and not with the card, which follows it.
    function onActiveChanged() { root.ev("keys", barKeysItem.active ? "on" : "off", barKeysItem.active ? root.keyStripFadeIn.ms : 0) }
    function onCursorChanged() { if (barKeysItem.active) root.ev("cursor", root.evName(barKeysItem.cursor)) }
  }
  // Neighbours make way over a time that grows with the gap (150 ms for an
  // icon, at most 260 ms), so wide widgets never sweep their neighbours.
  readonly property int dragMotionDuration: CellModel.dragDuration(vertical ? dragGapHeight : dragGapWidth, CellModel.iconGap(cellTokens))
  readonly property int dragMotionEasing: Easing.InOutSine
  readonly property real dragDeadZone: Style.space(3)
  property var managedOwner: null
  property var groups: []
  property var groupIndexes: ({ byId: Object.create(null), owner: Object.create(null) })
  function updateGroups(config) {
    var next = GroupsModel.groups(config).map(function(group) {
      var current = groupIndexes.byId[group.id]
      return RenderModel.equal(current, group) ? current : group
    })
    if (RenderModel.sameItems(groups, next)) return
    groupIndexes = RenderModel.groupIndex(next)
    groups = next
  }
  function groupFor(key) { return groupIndexes.owner[key] || null }
  function groupSlots(id, window) {
    var group = groupIndexes.byId[id]
    if (!group || !window || !window.widgetStore) return []
    var revision = window.widgetStore.revision
    return group.items.map(function(key) { return window.widgetStore.get(key) }).filter(function(slot) { return !!slot && !slot.groupHeader && !slot.blank })
  }
  function groupBadge(id, window) {
    var group = groupIndexes.byId[id]
    if (!group) return { count: 0, urgent: false }
    return GroupBadgeModel.aggregate(groupSlots(id, window).map(function(slot) { return slot.badgeInfo }), group.badgeMode)
  }
  readonly property var configuredEntries: RenderModel.entryIndex(barConfig && barConfig.layout || {})
  function layoutEntryFor(key) { return configuredEntries[key] || null }
  function activityPeeksFor(key, id) { return ManagedModel.peeksOnActivity(layoutEntryFor(key), id) }
  function quietActivityId(id) { return ManagedModel.quietActivity(id) }
  // Per-widget opt-out from sliding an autohidden bar out on activity.
  function setActivityPeek(key, enabled) {
    return writeConfig(function(config) {
      for (var section of SectionsModel.lists) {
        for (var entry of (config.bar.layout[section] || [])) {
          if (entry && entry.powerbarInstance === key) {
            if (enabled) delete entry.powerbarActivityPeek
            else entry.powerbarActivityPeek = false
            return
          }
        }
      }
    })
  }
  function editMemberBadge(key, field, value) {
    if (field !== "badgeProperty" && field !== "urgentProperty") return false
    var safe = GroupBadgeModel.propertyName(value, field === "badgeProperty")
    if (value.trim() && !safe) return false
    return editGroups(function(config) {
      for (var section of SectionsModel.lists) {
        for (var entry of (config.bar.layout[section] || [])) {
          if (entry && entry.powerbarInstance === key) {
            var name = field === "badgeProperty" ? "powerbarBadgeProperty" : "powerbarUrgentProperty"
            if (safe) entry[name] = safe
            else delete entry[name]
            return
          }
        }
      }
    })
  }
  // keepDrawer: a drop into an open drawer leaves it open, under the pointer.
  function editGroups(operation, keepDrawer) {
    if (!keepDrawer && !keepDrawerThroughEdit) closeManagedDrawer()
    return writeConfig(function(config) { operation(config) })
  }
  // Set while a drop into a drawer commits: the drawer (a group's or a zone's)
  // stays open under the pointer through the edit, and leaves on the exit grace.
  property bool keepDrawerThroughEdit: false
  // Config edits show at once and reach shell.json once the bar has settled
  // (ConfigStore.qml: the queue, the host's config under it, and the rule that
  // only a config naming Powerbar is written).
  // No write mid-gesture (a drag, its settle, a bar move); and none while the
  // user is at the bar either, since the write stalls the shell under them:
  // the pointer on a bar or in a drawer, the keyboard mode, a widget's panel
  // open. Those only delay it (ConfigStore idleWait).
  readonly property bool configWriteSettled: !barDragSource && !barDragSettling && !barMoveActive
  readonly property bool barInUse: barHovered || dropLinger || !!managedOwner || barKeys.active || !!activePopout
  // A pointer drop leaves the pointer where it was, but the bar reads it as
  // gone (hover out) until it moves again. So after a drop the bar counts as in
  // use until the pointer shows on it again, when hover tells once more, or
  // for 3 s, should it have left without crossing the bar.
  property bool dropLinger: false
  Timer { id: dropLingerTimer; interval: 3000; onTriggered: root.dropLinger = false }
  onBarDragSourceChanged: if (!barDragSource) { dropLinger = true; dropLingerTimer.restart() }
  onBarHoveredChanged: if (barHovered) { dropLinger = false; dropLingerTimer.stop() }
  signal configWriteFailed()
  readonly property string barId: manifest && manifest.id ? String(manifest.id) : "p0werj0int.powerbar"
  ConfigStore {
    id: configStore
    shell: root.shell
    barId: root.barId
    shown: root.barConfig
    settled: root.configWriteSettled
    idle: !root.barInUse
    heal: root.healEdit
    themeOf: root.themeOnBar
    // Qt 6.12 hands a `var` signal argument over as a reference wrapper whose
    // lists fail Array.isArray, so Omarchy's normalizeLayout would read an
    // empty layout and every widget would be rebuilt: take a plain copy.
    onShow: function(config) { root.barConfig = JSON.parse(JSON.stringify(config)) }
    onFailed: root.configWriteFailed()
  }
  // What the disk says of the theme and the bar (ThemeLayoutModel.onDisk), read
  // as the host hands a config over. blockAllReads, as blockLoading alone
  // answers a reload with the last text.
  component DiskText: FileView {
    blockAllReads: true
    printErrors: false
    function now() { reload(); return String(text() || "") }
  }
  DiskText { id: diskThemeName; path: root.stateHome + "/omarchy/current/theme.name" }
  DiskText { id: diskThemeBar; path: root.stateHome + "/omarchy/current/theme/unpacked/shell.json" }
  DiskText { id: diskThemeEdits; path: root.stateHome + "/omarchy/theme-layout-edits.json" }
  DiskText { id: diskOwnConfig; path: root.home + "/.config/omarchy/shell.json" }
  function themeOnBar() {
    return ThemeLayoutModel.onDisk(diskThemeName.now().trim(), diskThemeBar.now(), diskThemeEdits.now(), diskOwnConfig.now())
  }
  // Groups made on another layout than the one shown: they stay in the config.
  readonly property var groupsAside: configStore.groupsAside
  function canWriteConfig() { return configStore.canWrite() }
  // Edits shown but not yet in shell.json.
  readonly property bool configPending: configStore.pending
  function writeConfig(mutator) { return configStore.write(mutator) }
  function assignGroup(key, id, before, keepDrawer) {
    return editGroups(function(config) { GroupsModel.assign(config, key, id, before || "") }, keepDrawer)
  }
  function showGroups(screen, id) { preferencesPane.showGroup(screen, id || "") }
  // Live images of one screen's widgets, keyed by instance, so Preferences can
  // show each widget as it really looks. Widgets on the bar are captured with
  // their slot; drawer and group members, loaded but off the bar, render their
  // own item. Every image is also kept on disk, so a widget that is later
  // hidden, and therefore never loaded, still shows its last look.
  readonly property string widgetImageDir: (Quickshell.env("XDG_CACHE_HOME") || home + "/.cache") + "/powerbar/widgets"
  function widgetImageFile(key) { return widgetImageDir + "/" + String(key).replace(/[^A-Za-z0-9._-]/g, "_") + ".png" }
  // Preferences always draws the bar horizontally, so only a horizontal bar is
  // captured: a vertical bar's widgets lay themselves out for a column, and
  // capturing them would also overwrite the saved horizontal look.
  CaptureQueue { id: imageCaptures }
  function captureWidgetImages(screen, done, keys, valid) {
    if (vertical) return
    var jobs = []
    moduleSlots.forEach(function(slot) {
      if (!slot || (keys && keys.indexOf(slot.instanceKey) < 0)) return
      var window = slotWindow(slot)
      if (!window || !screen || !sameWindow(window, { screen: screen })) return
      var onBar = slot.mainVisible && slot.visible
      var item = onBar ? slot.presentationItem : slot.needsPlaceholder ? null : slot.activeItem
      if (!item || typeof item.grabToImage !== "function") return
      var width = onBar ? item.width : Math.max(item.width, item.implicitWidth)
      var height = onBar ? item.height : Math.max(item.height, item.implicitHeight)
      if (width <= 0 || height <= 0) return
      var key = slot.instanceKey, record = slot.record, prepared = false
      jobs.push({ key: String(screen.name) + ":" + key, item: item,
        size: Qt.size(Math.ceil(width * 2), Math.ceil(height * 2)),
        prepare: function(job) {
          // A queued readback starts on a later frame: use the current geometry
          // and the current bar/drawer source at that point.
          onBar = slot.mainVisible && slot.visible
          item = onBar ? slot.presentationItem : slot.needsPlaceholder ? null : slot.activeItem
          if (!item || typeof item.grabToImage !== "function") return false
          width = onBar ? item.width : Math.max(item.width, item.implicitWidth)
          height = onBar ? item.height : Math.max(item.height, item.implicitHeight)
          if (width <= 0 || height <= 0) return false
          prepared = true
          job.item = item
          job.size = Qt.size(Math.ceil(width * 2), Math.ceil(height * 2))
          return true
        },
        valid: function() {
          return (!valid || valid()) && !root.vertical && slot && slot.record === record
            && window && window.moduleItems.indexOf(slot) >= 0
            && (!prepared || (onBar ? slot.mainVisible && slot.presentationItem === item : slot.activeItem === item))
        },
        accept: function(result) {
          var face = root.faceOf(slot, onBar, width, height)
          // The result is kept with the snapshot: an itemgrabber url is only
          // valid while its result lives, and an image that loads it later
          // (a page shown again, a rebuilt tile) would otherwise draw nothing.
          done(key, { url: result.url, result: result, width: width, height: height, face: face })
          if (GroupsModel.isGroupKey(key)) return
          result.saveToFile(root.widgetImageFile(key))
          root.recordFace(key, face)
        }
      })
    })
    imageCaptures.enqueue(jobs)
  }
  // Widget images can show private text (a window title, a track), so
  // Powerbar's folders are its user's alone before anything is written there:
  // the cache folder is made 0700, and on every start the cache and icon
  // folders are closed again (go=), which also closes those an earlier
  // version made 0755 with files 0644. A link or a folder owned by someone
  // else is left alone.
  Process {
    running: true
    command: ["sh", "-c", 'umask 077; mkdir -p -- "$1" || exit 1; ' +
      'for d in "${1%/*}" "$2"; do [ -d "$d" ] && [ ! -L "$d" ] && [ -O "$d" ] && chmod -R go= -- "$d"; done; true',
      "sh", root.widgetImageDir, (Quickshell.env("XDG_DATA_HOME") || root.home + "/.local/share") + "/powerbar"]
  }
  // Seed the image cache once the bar has settled, so widgets hidden later
  // keep a real look even if Preferences was never opened while they showed.
  Timer {
    interval: 5000
    running: true
    onTriggered: {
      // Everything loaded so far is captured here; only later arrivals are new.
      for (var slot of root.moduleSlots) if (slot && slot.instanceKey) root.lookKnownKeys[slot.instanceKey] = true
      root.pendingLookKeys = []
      root.widgetLooksSeeded = true
      // Widgets loaded so far were read 2 s after they loaded (glyphReadDelay);
      // only ones still waiting are read here. Preferences reads all on open.
      if (root.widgetGlyphsLoaded) {
        var loaded = root.glyphPendingKeys
        root.glyphPendingKeys = Object.create(null)
        root.readWidgetGlyphs(loaded)
      }
      if (Quickshell.screens.length) root.captureWidgetImages(Quickshell.screens[0], function() {})
    }
  }
  // How a captured image sits on the bar, so Preferences can lay it out the
  // way the bar does: its size, where its ink starts and how long
  // it is, whether it reads as a glyph, and the text colour it was drawn in
  // (an image from another theme no longer matches the bar). Ink is only
  // known for a widget captured on the bar itself.
  function faceOf(slot, onBar, width, height) {
    var face = { w: width, h: height, ink: colorHex(barForeground) }
    if (onBar && slot.ink && slot.ink.length > 0) {
      face.inkStart = slot.ink.start
      face.inkLength = slot.ink.length
      face.glyph = CellModel.isGlyph(slot.ink.length, slot.ink.glyph)
      face.cap = !slot.manyTargets
    }
    return face
  }
  readonly property string widgetFaceFile: widgetImageDir.slice(0, widgetImageDir.lastIndexOf("/")) + "/faces.json"
  property var widgetFaces: ({})
  property bool widgetFacesLoaded: false
  FileView {
    id: widgetFaceStore
    path: root.widgetFaceFile
    atomicWrites: true
    printErrors: false
    onLoaded: if (!root.widgetFacesLoaded) { root.widgetFaces = root.parseFaces(text()); root.widgetFacesLoaded = true }
    onLoadFailed: root.widgetFacesLoaded = true
  }
  function parseFaces(text) {
    try {
      var data = JSON.parse(String(text || "{}"))
      return data && typeof data === "object" && !Array.isArray(data) ? data : {}
    } catch (e) {
      if (String(text || "").trim()) console.warn("powerbar: ignoring an unreadable widget face cache: " + e)
      return {}
    }
  }
  // Captures come one or two a frame (CaptureQueue), forty or so after the
  // start: their faces are published together, once the run has gone quiet,
  // so what reads widgetFaces (the layout editor) updates once, not per widget.
  property var pendingFaces: ({})
  function recordFace(key, face) {
    if (!key || !face) return
    pendingFaces[key] = face
    facePublish.restart()
  }
  Timer { id: facePublish; interval: 100; onTriggered: root.publishFaces() }
  function publishFaces() {
    var next = Object.assign({}, widgetFaces), pending = pendingFaces
    pendingFaces = ({})
    for (var key in pending) {
      var face = pending[key]
      // A drawer capture knows no ink; it keeps what the bar measured before.
      var before = next[key]
      if (face.inkLength === undefined && before && before.inkLength !== undefined && before.w === face.w && before.h === face.h)
        face = Object.assign({}, before, { ink: face.ink })
      next[key] = face
    }
    widgetFaces = next
    faceWriteDelay.restart()
  }
  Timer {
    id: faceWriteDelay
    interval: 1000
    onTriggered: {
      var keys = {}
      for (var zone of SectionsModel.lists)
        for (var entry of ((root.barConfig.layout || {})[zone] || [])) if (entry && entry.powerbarInstance) keys[entry.powerbarInstance] = true
      var kept = {}
      for (var key in root.widgetFaces) if (keys[key] || !Object.keys(keys).length) kept[key] = root.widgetFaces[key]
      widgetFaceStore.setText(JSON.stringify(kept) + "\n")
    }
  }
  // Each widget's own glyph, read from the button it draws (GlyphModel), for
  // Preferences to show where it has no image of the widget: a vertical bar is
  // never captured, and a widget added since the last capture has none. The
  // glyph is the same either way the bar faces, so it is read at both, and kept
  // on disk so a widget that is later hidden, and never loaded, keeps its own.
  readonly property string widgetGlyphFile: widgetImageDir.slice(0, widgetImageDir.lastIndexOf("/")) + "/glyphs.json"
  property var widgetGlyphs: ({})
  property bool widgetGlyphsLoaded: false
  property bool widgetLooksSeeded: false
  FileView {
    id: widgetGlyphStore
    path: root.widgetGlyphFile
    atomicWrites: true
    printErrors: false
    onLoaded: root.takeWidgetGlyphs(text())
    onLoadFailed: root.takeWidgetGlyphs("")
  }
  function takeWidgetGlyphs(text) {
    if (widgetGlyphsLoaded) return
    widgetGlyphs = GlyphModel.parse(text)
    widgetGlyphsLoaded = true
    glyphReadDelay.restart()
  }
  // Omarchy's WidgetButton (and BarIconButton, which extends it), by shape.
  function glyphButtons(item) {
    var out = [], stack = [item], seen = 0
    while (stack.length && seen < 400) {
      var node = stack.pop()
      seen++
      if (!node) continue
      if (typeof node.text === "string" && node.labelWidth !== undefined && node.textRotation !== undefined)
        out.push({ text: node.text, font: String(node.fontFamily || ""), visible: node.visible !== false && node.opacity !== 0,
          size: node.glyphFontSize > 0 ? node.glyphFontSize : Number(node.fontSize) || 0 })
      var kids = node.children
      if (kids) for (var i = kids.length - 1; i >= 0; i--) stack.push(kids[i])
    }
    return out
  }
  // Widgets that loaded since the last read; read once each, on one monitor
  // (every monitor draws the same glyph). No `only`: every widget.
  property var glyphPendingKeys: Object.create(null)
  function readWidgetGlyphs(only) {
    if (!widgetGlyphsLoaded) return
    var store = widgetGlyphs, read = Object.create(null)
    for (var slot of moduleSlots) {
      if (!slot || slot.groupHeader || !slot.instanceKey || !slot.activeItem || read[slot.instanceKey]) continue
      if (only && !only[slot.instanceKey]) continue
      read[slot.instanceKey] = true
      var found = GlyphModel.pick(glyphButtons(slot.activeItem))
      store = found ? GlyphModel.merge(store, slot.instanceKey, found) : GlyphModel.forget(store, slot.instanceKey)
    }
    var keys = []
    for (var zone of SectionsModel.lists)
      for (var entry of ((barConfig.layout || {})[zone] || [])) if (entry && entry.powerbarInstance) keys.push(entry.powerbarInstance)
    // A theme's layout lists its own widgets alone: the user's keep theirs.
    if (keys.length && !configStore.layoutOwner) store = GlyphModel.prune(store, keys)
    if (store === widgetGlyphs) return
    widgetGlyphs = store
    widgetGlyphStore.setText(JSON.stringify(store) + "\n")
  }
  // A widget that (re)loads is read again once it has filled its button. One
  // that is new to this session also gets its image saved, on a horizontal
  // bar; a rebuild of known widgets (every config write) captures nothing.
  property var pendingLookKeys: []
  property var lookKnownKeys: Object.create(null)
  function widgetLoaded(key) {
    if (key && !lookKnownKeys[key] && pendingLookKeys.indexOf(key) < 0) pendingLookKeys = pendingLookKeys.concat([key])
    if (key) glyphPendingKeys[key] = true
    glyphReadDelay.restart()
  }
  Timer {
    id: glyphReadDelay
    interval: 2000
    onTriggered: {
      if (root.widgetGlyphsLoaded) {
        var loaded = root.glyphPendingKeys
        root.glyphPendingKeys = Object.create(null)
        root.readWidgetGlyphs(loaded)
      }
      root.pruneSessionMaps()
      if (!root.widgetLooksSeeded) return
      var keys = root.pendingLookKeys
      root.pendingLookKeys = []
      for (var key of keys) root.lookKnownKeys[key] = true
      if (keys.length && Quickshell.screens.length) root.captureWidgetImages(Quickshell.screens[0], function() {}, keys)
    }
  }
  property var activityDeadlines: Object.create(null)
  property var slotCopies: Object.create(null)
  // Per-widget session state forgets widgets that are gone: no slot shows them
  // and the layout no longer lists them (a rebuild re-creates slots, so a
  // missing slot alone is not enough), an activity whose time is up, a panel
  // that was destroyed. Runs after widgets (re)load (glyphReadDelay).
  function pruneSessionMaps() {
    var listed = Object.create(null), any = false
    for (var zone of SectionsModel.lists)
      for (var entry of ((barConfig.layout || {})[zone] || [])) if (entry && entry.powerbarInstance) { listed[entry.powerbarInstance] = true; any = true }
    if (any) for (var known in lookKnownKeys) if (!listed[known] && !slotCopies[known]) delete lookKnownKeys[known]
    var now = Date.now()
    for (var key in activityDeadlines) if (!slotCopies[key] && !(activityDeadlines[key] > now)) delete activityDeadlines[key]
    var live = popupPlacements.filter(function(record) { return !!record.panel })
    if (live.length !== popupPlacements.length) popupPlacements = live
  }
  // Drawer timing is fixed; Preferences no longer offers it. The shell.json
  // keys still override it for anyone who sets them by hand. Activity keeps a
  // drawer widget on the bar exactly as long as an autohidden bar peeks for it,
  // so the widget and its island leave together.
  readonly property real managedRevealSeconds: ManagedModel.seconds(barConfig.powerbarManagedRevealSeconds, ManagedModel.revealSeconds)
  readonly property real managedEntrySeconds: ManagedModel.seconds(barConfig.powerbarManagedEntryGraceSeconds, ManagedModel.graceSeconds)
  readonly property real managedExitSeconds: ManagedModel.seconds(barConfig.powerbarManagedExitGraceSeconds, ManagedModel.graceSeconds)

  // On-demand widgets either open in a drawer island when their zone is
  // hovered ("drawer"), or wait behind the zone's dots and expand in the bar
  // when the dots are hovered ("inline"; docs/design/zone-fit.md), or open
  // from the dots in a menu of icons and names ("menu"), or open in a shelf:
  // the drawer's strip joined to the bar's edge, one surface with it
  // ("shelf"; on-demand-drawers.md DEMAND-120). The shelf works as the drawer
  // does; only its look and motion differ.
  // The notch has no drawers: its on-demand widgets expand in the bar, or
  // hang in a menu below the ear's dots.
  readonly property string onDemandMode: notchMode && barOptions.onDemand !== "menu" ? "inline" : barOptions.onDemand
  readonly property bool onDemandInline: onDemandMode === "inline"
  readonly property bool onDemandMenu: onDemandMode === "menu"
  readonly property bool onDemandShelf: onDemandMode === "shelf"
  // On-demand widgets wait behind their zone's dots (inline and menu).
  readonly property bool onDemandDots: onDemandInline || onDemandMenu
  // The keyboard mode's key strip (Preferences → Behavior → Keyboard).
  readonly property bool keyLegend: barOptions.keyLegend
  // The count badge on a zone's dots (drawer handle and yield marker).
  readonly property bool dotsBadge: barOptions.dotsBadge
  onOnDemandModeChanged: closeManagedDrawer()

  function closeManagedDrawer() { if (managedOwner) managedOwner.close("immediate") }
  onBarHiddenChanged: if (barHidden) closeManagedDrawer()
  // How long an autohidden bar, or one island, stays out after a widget changes.
  readonly property int autoHidePeekMs: Math.round(managedRevealSeconds * 1000)
  // Widgets load their first values just after the bar (re)builds; that is
  // not activity, so peeks wait until the bar has settled.
  property real peekQuietUntil: Date.now() + 6000
  onBarConfigSerialChanged: peekQuietUntil = Date.now() + 6000
  // Widget activity on an autohidden or switched-off bar: a badge brings out
  // the widget, or its group's icon, alone (PeekBadge), and the bar
  // highlights it meanwhile (DEMAND-14).
  readonly property bool activityPeeks: autoHideActivity && (autoHide || barOffFlag)
  function autoHidePeek(slot) {
    if (!activityPeeks || !slot) return
    if (!activityPeeksFor(slot.instanceKey, slot.moduleName)) return
    if (Date.now() < peekQuietUntil) return
    var window = slotWindow(slot)
    if (!window || typeof window.peek !== "function") return
    var target = slot
    if (slot.memberGroup) {
      target = moduleSlots.find(function(s) {
        return s && s.groupHeader && s.entry.powerbarGroupId === slot.memberGroup.id && sameWindow(slotWindow(s), window)
      }) || slot
    }
    window.peek(target)
    target.flashActivity()
  }
  function reportActivity(key) {
    if (!key) return
    var until = ManagedModel.deadline(Date.now(), managedRevealSeconds)
    setActivityDeadline(key, until)
    var owner = groupFor(key)
    if (owner && owner.visibility === "managed") setActivityDeadline(GroupsModel.groupKey(owner.id), until)
  }
  function setActivityDeadline(key, until) {
    activityDeadlines[key] = until
    for (var slot of (slotCopies[key] || [])) if (slot) slot.activityUntil = until
  }
  // Whether this config still follows the old visibility default (widgets not
  // from Omarchy On demand) until healVisibility writes it down.
  readonly property bool legacyVisibility: ManagedModel.legacyDefaults(barConfig)
  // Not from Omarchy: a command or QML module, or a plugin the registry does
  // not call first-party (by its id while the registry has not loaded it).
  function thirdPartyEntry(entry) {
    if (customModuleType(entry)) return true
    var id = canonicalWidgetId(entryId(entry))
    var metadata = barWidgetRegistry.metadataFor(id)
    return metadata ? metadata.firstParty !== true : id.indexOf("omarchy.") !== 0
  }
  // What Powerbar writes back into a config it is handed (HealModel): the
  // edit the store queues with a config from the host before showing it, so
  // the bar never shows it unhealed while it can be written. Decided here,
  // once, in plain values: the store runs the edit again on every config the
  // host delivers until it is written. extra: installedThemes from a listing
  // just read, zoneModesSaved once their copy is saved.
  function healEdit(bar, extra) {
    var plan = HealModel.heal(bar, {
      previous: shownLayouts[configStore.layoutOwner] || null, ownLayout: !configStore.layoutOwner, theme: themeName, thirdParty: thirdPartyEntry, newInstance: newInstanceKey,
      installedThemes: extra && extra.installedThemes, zoneModesSaved: extra && extra.zoneModesSaved
    })
    return plan ? function(config) { HealModel.apply(config.bar, plan) } : null
  }
  // The shown config, healed, for what changes without a new config.
  function heal(extra) {
    var edit = healEdit(barConfig, extra)
    if (edit) writeConfig(edit)
  }
  function newInstanceKey() { return "pw-" + Date.now().toString(36) + "-" + Math.random().toString(36).slice(2) }
  onShellChanged: heal()
  // zone: a region, or in menu mode one side's token ("center:start").
  function managedSlots(zone, window) {
    var token = String(zone || ""), region = token.split(":")[0], sided = token !== region
    var slots = (window && window.moduleItems || []).filter(function(slot) {
      return slot && slot.moduleName && slot.region === region && (!sided || slot.inlineToken === token)
        && (slot.managed || slot.fitFolded) && !slot.memberGroup && !slot.blank
    })
    // Widgets folded off the bar come first, then the zone's managed ones.
    return slots.filter(function(slot) { return slot.fitFolded }).concat(slots.filter(function(slot) { return !slot.fitFolded }))
  }
  function targetsForSlot(slot) { return slot ? slot.slotTargets : [] }
  // Whether a target is drawn in its slot: shown, not faded out, and not cut
  // off by a clipping parent (the indicators keep their folded icons in a
  // zero-width clip, transparent).
  function targetPainted(target, slot) {
    if (!target || !target.visible || target.width <= 0 || target.height <= 0 || target.concealed === true) return false
    var opacity = 1
    for (var p = target; p && p !== slot; p = p.parent) {
      if (!p.visible) return false
      opacity *= p.opacity
      if (opacity <= 0.01) return false
      if (p !== target && p.clip) {
        var c = target.mapToItem(p, target.width / 2, target.height / 2)
        if (p.width <= 0 || p.height <= 0 || c.x < 0 || c.y < 0 || c.x > p.width || c.y > p.height) return false
      }
    }
    return true
  }
  property var targetSlots: []
  property var pendingTargets: []
  property var targetWatches: []
  Component {
    id: targetWatchFactory
    TargetOwnerObserver {
      id: watch
      onChanged: {
        if (!root) return
        if (target) root.refreshTargetOwner(target)
        else root.dropTargetWatch(watch)
      }
    }
  }
  function dropTargetWatch(watch) {
    var record = targetWatches.find(function(record) { return record.watch === watch })
    if (!record) return
    var owned = pluginObjectRecord(record.target)
    unregisterClickTarget(record.target)
    if (owned) {
      if (owned.popout) releasePopout(record.target)
      apiSync.removeTarget(owned.pluginId, record.target)
      pluginObjectOwners = pluginObjectOwners.filter(function(item) { return item !== owned })
    }
  }
  function refreshTargetOwner(target) {
    if (!target) { unregisterClickTarget(target); return }
    if (clickTargets.indexOf(target) < 0) return
    var previous = targetSlots.find(function(record) { return record.target === target })
    var next = resolveTargetSlot(target)
    if (previous && previous.slot === next) return
    if (previous) {
      detachTarget(previous.slot, target)
      targetSlots = targetSlots.filter(function(record) { return record !== previous })
    }
    pendingTargets = pendingTargets.filter(function(item) { return item !== target })
    if (!attachTarget(target)) pendingTargets.push(target)
  }
  // A slot's own list of targets. A slot that is being destroyed may already
  // have lost its properties while its widget's buttons unregister.
  function detachTarget(slot, target) {
    if (slot && Array.isArray(slot.slotTargets)) slot.slotTargets = slot.slotTargets.filter(function(item) { return item !== target })
  }
  // A destroyed slot's records go with it, so nothing later reads the dead slot.
  function forgetSlotTargets(slot) {
    targetSlots = targetSlots.filter(function(record) { return record.slot !== slot })
  }
  function itemWithin(item, ancestor) {
    for (var p = item; p; p = p.parent) if (p === ancestor) return true
    return false
  }
  function resolveTargetSlot(target) {
    if (!target || target.powerbarPlaceholder === true) return null
    for (var parent = target; parent; parent = parent.parent)
      if (parent.powerbarSlotOwner) return parent.powerbarSlotOwner
    return null
  }
  function attachTarget(target) {
    if (target && target.powerbarPlaceholder === true) return true
    var slot = resolveTargetSlot(target)
    if (!slot) return false
    if (slot.slotTargets.indexOf(target) < 0) slot.slotTargets = slot.slotTargets.concat([target])
    targetSlots.push({ target: target, slot: slot })
    return true
  }
  function resolvePendingTargets() {
    var pending = pendingTargets
    pendingTargets = []
    for (var target of pending) if (clickTargets.indexOf(target) >= 0 && !attachTarget(target)) pendingTargets.push(target)
  }
  // The keyboard's commands pick their bar one way (focusedBarWindow): the
  // focused monitor's, another only while no monitor is focused.
  // A zone by its list (centerBegin) or its drawer (center): the center's
  // three lists share the center's drawer.
  function openManagedZone(zone) {
    zone = SectionsModel.zoneOf(zone)
    if (SectionsModel.zones.indexOf(zone) < 0) return
    var window = focusedBarWindow()
    if (window && window.managedDrawer) window.managedDrawer.openZone(zone, true)
  }

  IpcHandler {
    target: "powerbar"
    function preferences(): void {
      var name = root.focusedScreenName()
      var screens = Quickshell.screens
      var screen = screens.find(function(screen) { return screen.name === name }) || screens[0]
      preferencesPane.show(screen)
    }
    function closePreferences(): void { preferencesPane.close() }
    // Behavior → Keyboard with the cursor on the keyboard mode's shortcut: where
    // the first start's notification leads (KEYS-84).
    function preferencesKeyboard(): void { root.showPreferencesKeyboard() }
    function preferencesPage(page: int): void {
      if (!preferencesPane.opened) preferences()
      preferencesPane.setPage(PreferencesModel.pageIndex(page, preferencesPane.pages.length))
    }
    function managed(zone: string): void { root.openManagedZone(zone) }
    function closeManaged(): void { root.closeManagedDrawer() }
    // The keyboard mode on the focused monitor's bar (Super+B by default).
    function keys(): void { root.barKeys.toggle() }
    function keysStatus(): string { return JSON.stringify(root.barKeys.status()) }
    function group(id: string): void {
      var target = root.focusedBarWindow()
      var slot = target && root.moduleSlots.find(function(s) {
        return s.groupHeader && s.entry.powerbarGroupId === id && root.sameWindow(root.targetWindow(s), target)
      })
      if (slot) root.targetWindow(slot).managedDrawer.openGroup(id, slot, true)
    }
    // A group's shortcut: opens its drawer for the keyboard, or closes it.
    function toggleGroup(id: string): void {
      var owner = root.managedOwner
      if (owner && owner.opened && owner.groupId === id) root.closeManagedDrawer()
      else group(id)
    }
    // Groups is the second page (Layout, Groups, Look, Behavior).
    function groupsPreferences(): void { preferences(); preferencesPane.setPage(1) }
    function popupStatus(): string {
      return JSON.stringify(root.popupPlacements.filter(function(record) { return record.panel && record.panel.open }).map(function(record) {
        var panel = record.panel
        return { position: panel.barPos, x: panel.cardOrigin.x, y: panel.cardOrigin.y, width: panel.contentWidth, height: panel.contentHeight, screenWidth: panel.screenW, screenHeight: panel.screenH, gap: panel.gap, barExtent: root.barExtent }
      }))
    }
    function drawerStatus(): string {
      var drawer = root.managedOwner
      return JSON.stringify(drawer ? { opened: drawer.opened, aside: drawer.steppedAside, opacity: Math.round(drawer.opacity * 100) / 100, zone: drawer.zone, token: drawer.token, groupId: drawer.groupId,
        submenu: drawer.submenu && drawer.submenu.opened ? { groupId: drawer.submenu.groupId, keyboard: drawer.submenu.keyboardMode, cursor: drawer.submenu.cursor, focused: drawer.submenu.activeFocus, x: drawer.submenu.x, y: drawer.submenu.y, width: drawer.submenu.width, height: drawer.submenu.height, ids: drawer.submenu.slots.map(function(s) { return s.moduleName }) } : null, memberDisplay: drawer.memberDisplay, stripVertical: drawer.stripVertical, surfaceRole: drawer.surfaceRole, surfaceRadius: drawer.surfaceRadius, themeRadius: Style.cornerRadius, crossLength: drawer.crossLength, desiredCross: drawer.desiredCross, reveal: drawer.reveal, width: drawer.width, height: drawer.height, entered: drawer.entered, sourceHovered: drawer.sourceHovered, hovered: drawer.containsMouse, keyboard: drawer.keyboardMode, cursor: drawer.cursor, selectionVisible: drawer.selectionVisible, focused: drawer.activeFocus, ids: drawer.slots.map(function(s) { return s.moduleName }), count: drawer.slots.length } : { opened: false })
    }
    function managedStatus(): string {
      return JSON.stringify(root.moduleSlots.filter(function(s) { return s.managed }).map(function(s) {
        return { id: s.moduleName, key: s.instanceKey, zone: s.region, revealed: s.activityVisible, mainVisible: s.mainVisible, inDrawer: !!s.drawerHost, panelOpen: s.panelOpen, observing: s.activityTargets.length }
      }))
    }
    function fitStatus(): string {
      return JSON.stringify(barPanels.instances.map(function(w) {
        return { screen: w.screen ? w.screen.name : "", moments: w.zoneFitMoments, fit: w.zoneFit }
      }))
    }
    // Everything Preferences reads and changes, without Preferences
    // (BarCli.qml; `help` lists every function).
    function status(): string { return cliItem.status() }
    function get(setting: string): string { return cliItem.get(setting) }
    function set(setting: string, value: string): string { return cliItem.set(setting, value) }
    function reset(setting: string): string { return cliItem.reset(setting) }
    function toggle(setting: string): string { return cliItem.toggle(setting) }
    function settings(): string { return cliItem.settings() }
    function widgets(): string { return JSON.stringify(cliItem.widgetList()) }
    function setWidget(widget: string, change: string): string { return cliItem.setWidget(widget, change) }
    function groups(): string { return JSON.stringify(cliItem.groupList()) }
    function newGroup(name: string): string { return cliItem.newGroup(name) }
    function setGroup(group: string, change: string): string { return cliItem.setGroup(group, change) }
    function removeGroup(group: string): string { return cliItem.removeGroup(group) }
    function shortcuts(): string { return cliItem.shortcuts() }
    function clearShortcuts(): string { return cliItem.clearShortcuts() }
    function show(): string { return cliItem.show() }
    function hide(): string { return cliItem.hide() }
    function keysOn(): string { return cliItem.keysOn() }
    function keysOff(): string { return cliItem.keysOff() }
    function keysSearch(): string { return cliItem.keysSearch() }
    function build(): string { return cliItem.build() }
    function help(): string { return cliItem.help() }
  }

  // The code this shell runs (`powerbar build`): BuildStamp.sh runs on the
  // plugin's own folder each time the bar loads, and BuildModel keeps the
  // process's first answer. tools/build-check.sh compares that with the
  // checkout, so a restart that kept older code is caught. `omarchy plugin
  // update` rescans plugins, which rebuilds the bar on the old code, so a later
  // answer that differs is the moment to ask for a restart (INTEG-160).
  readonly property string pluginDir: decodeURIComponent(Qt.resolvedUrl(".").toString().replace(/^file:\/\//, "")).replace(/\/$/, "")
  property var buildStamp: ({ digest: "", commit: "", dirty: false, version: "", loadedAt: "" })
  property bool restartNeeded: false
  Process {
    running: true
    command: ["bash", root.pluginDir + "/BuildStamp.sh", root.pluginDir]
    stdout: SplitParser { onRead: function(line) {
      try {
        var build = BuildModel.observe(JSON.parse(line), new Date().toISOString())
        root.buildStamp = build.running
        root.restartNeeded = build.behind
        if (build.notify) restartNotice.running = true
      } catch (e) { console.warn("powerbar: build stamp unreadable: " + line) }
    } }
  }
  // Critical, so it stays until dismissed: the bar is on old code until then.
  // Transient, so Omarchy doesn't restore it after the restart it asks for.
  Process {
    id: restartNotice
    command: ["notify-send", "-a", "Powerbar", "-u", "critical", "--transient", "Powerbar updated",
      "The bar runs the old code until you restart the shell: omarchy restart shell"]
  }

  // The omarchy-shell host injects omarchyPath from OMARCHY_PATH.
  property string omarchyPath: Quickshell.env("OMARCHY_PATH")
  // Injected by the host shell so bar slots can resolve enabled widgets.
  property var barWidgetRegistry: fallbackBarWidgetRegistry
  // Omarchy hands a full bar a copy of its widget registry. A copy taken while
  // the shell reloads its widgets (switching the bar does) lists widgets whose
  // component is already destroyed, and nothing refreshes it until the shell
  // registers another widget; a widget just put on the bar has none until the
  // edit is saved. widgetRepair loads those from their own plugins.
  WidgetRepair {
    id: repairItem
    registry: root.barWidgetRegistry
    placed: root.placedWidgetIds
  }
  property alias widgetRepair: repairItem
  // Read-only registry view for third-party full bars; the built-in bar does
  // not otherwise need it, but declaring it keeps clone construction atomic.
  property var pluginRegistry: null
  // Injected by the host shell every time shell.json is reloaded. Holds the
  // `bar:` subtree: position, layout. The host owns file IO;
  // the bar just renders whatever it's handed. The bar font follows the
  // OS-level fontconfig monospace binding — it is not stored in shell.json.
  property var barConfig: ({})
  // The Notch style: on the top edge of a notched screen the centre's two
  // sides grow out of the camera as its ears (Left of center with Left, the
  // box and Right of center with Right). Elsewhere it draws as islands.
  // Its zones are black and light-lettered on every screen: widgets take one
  // bar colour, and the notched screen's zones blend into the camera. No
  // shadow, blur or border there: the camera has none.
  readonly property bool notchStyle: barOptions.style === "notch"
  readonly property bool notchMode: notchStyle && position === "top" && !!screenNotch
  // Injected by the host shell. Used for shell-wide actions such as opening
  // settings and persisting inline widget state.
  property var shell: null
  // Manifest for the active bar option. Present for custom bars and useful for
  // diagnostics; the built-in bar does not otherwise need it.
  property var manifest: null
  QtObject {
    id: fallbackBarWidgetRegistry
    property var widgets: ({})
    property int revision: 0
    function metadataFor(id) { return null }
  }
  // Mirrors the on-disk `bar-off` flag so the user can hide the bar without
  // killing the entire shell. Hidden bars stay mapped and slide their strip
  // past the screen edge, without an exclusion zone, so activity can still
  // peek; updated by the FileView watcher further down.
  property bool barOffFlag: false
  // The keyboard mode shows a switched-off bar while it lasts; the flag itself
  // is never touched.
  readonly property bool barHidden: barOffFlag && !barKeysItem.active
  // Widgets pause their motion behind the lock screen (Omarchy since r9881).
  readonly property bool sessionLocked: !!shell && shell.sessionLocked === true
  property string home: Quickshell.env("HOME")
  property string stateHome: home + "/.local/state"
  property string omarchyConfigDir: home + "/.config/omarchy"
  property var fallbackBarConfig: ({
    position: "top",
    transparent: false,
    layout: { left: [], centerBegin: [], center: [], centerEnd: [], right: [] }
  })
  property var layoutConfig: fallbackBarConfig.layout
  // The registry ids of the widgets on the bar, drawers and groups included.
  readonly property var placedWidgetIds: [].concat.apply([], SectionsModel.lists.map(function(list) { return layoutConfig && layoutConfig[list] || [] }))
    .filter(function(entry) { return entry && !entry.powerbarGroupId && !customModuleType(entry) })
    .map(function(entry) { return canonicalWidgetId(entryId(entry)) })
  property bool requestedTransparent: false
  property bool useTransparentForeground: false
  property bool transparent: false
  // Omarchy's bar background (AppearanceModel.barBackground): opaque, glassy
  // (see-through and blurred) or none (the transparent above).
  property string backgroundLook: "opaque"
  // Glassy until a clear bar has its text colour: a glassy bar going clear
  // stays glassy until then rather than flashing opaque, as Omarchy's does.
  property bool glassy: false
  // An Omarchy with glassy ships the Hyprland toggle that blurs behind it.
  property bool omarchyGlassy: false
  FileView {
    path: (root.omarchyPath || "/usr/share/omarchy") + "/default/hypr/toggles/bar-glassy.lua"
    printErrors: false
    onLoaded: root.omarchyGlassy = true
  }
  // The look Hyprland's blur behind the bar was last synced for.
  property string glassSyncedLook: ""
  onOmarchyGlassyChanged: syncGlass()
  // Hyprland blurs behind a glassy bar only while Omarchy's bar-glassy toggle
  // is on, and `omarchy-bar sync-glass` sets it from shell.json, as Omarchy's
  // bar has it do whenever the look changes. Powerbar shows an edit before it
  // is saved, so the sync waits (up to 3 s) for shell.json to agree on glassy or
  // not, all the sync reads: opaque and none need not match, a config with no
  // background is opaque here and none to a newer Omarchy (LOOK-140).
  function syncGlass() {
    var look = backgroundLook
    if (!omarchyGlassy || look === glassSyncedLook) return
    glassSyncedLook = look
    Util.execDetached("for i in $(seq 30); do [ \"$(omarchy-bar background 2>/dev/null)\" " + (look === "glassy" ? "=" : "!=")
      + " glassy ] && break; sleep 0.1; done; omarchy-bar sync-glass")
  }
  property int centerHoverCount: 0
  readonly property bool centerSectionHovered: centerHoverCount > 0
  property bool centerSectionRevealHeld: false
  // The indicators widen on their own hover, a step before openCenterReveal
  // holds the reveal: the fit counts the moment from the hover, or that step
  // would pass for the bar's resting layout.
  readonly property bool centerRevealMoment: centerSectionRevealHeld || (centerSectionHovered && centerRevealBlocks === 0)
  // A centre side expanding inline, or asked for on its dots, keeps the
  // indicators' hover reveal from opening; it never closes one already open.
  // The dots sit at the outer end of the side the indicators grow, so either
  // change would slide them out from under the pointer resting on them (and
  // slide another zone's widgets in). Counted per bar window.
  property int centerRevealBlocks: 0
  // When the block lifts with the pointer still on the centre (a swipe across
  // the dots, an expansion that collapsed), the reveal opens.
  onCenterRevealBlocksChanged: if (centerRevealBlocks === 0) Qt.callLater(root.openCenterReveal)
  // One bar surface exists per monitor and each reports into this count, so a
  // pointer crossing between monitors stays counted however events interleave.
  property int barHoverCount: 0
  readonly property bool barHovered: barHoverCount > 0
  property bool centerHoverRevealSuppressed: false
  property int barConfigSerial: 0
  property bool reconcilingStructure: false
  property string position: "top"
  // Resolves through fontconfig at paint time (Style.font.family defaults
  // to "monospace"), so changing the system font (via `omarchy-font-set`)
  // updates the bar without a reload.
  property string fontFamily: Style.font.family
  // Bound to the central Color singleton so the bar tracks shell.toml's
  // [bar] section. Property names kept for the rest of this file's bindings.
  property color themeForeground: Commons.Color.bar.text
  property color themeContrastForeground: Commons.Color.background
  property color transparentForeground: Commons.Color.bar.text
  // The text of the panels the bar opens; barForeground is the bar's own.
  property color foreground: Commons.Color.popups.text
  // Text and icons on every Powerbar surface (Bar > Surface > Text and icons):
  // the theme's colours unless a fixed light or dark one is chosen. Omarchy's
  // transparent bar guesses a colour from the wallpaper; Powerbar draws a
  // surface in every style and cannot know what shows through it, so it never
  // guesses (AppearanceModel.foreground).
  readonly property string foregroundChoice: AppearanceModel.foreground(appearanceConfig, themeName)
  // Shape, Surface and Shadow follow the theme, the user's values for every
  // theme, or the user's values for this theme (AppearanceModel, "scopes").
  // The theme's part is its powerbar.toml where it ships one, then Omarchy's.
  property var themeFileLook: ({})
  // A theme that draws its own cards (a picture frame, a bevel, lines over
  // them) or arranges the bar starts on its own look (AppearanceModel.defaultScope).
  readonly property var themeCardBorder: Border.surfaceSpec("popups", "border", Commons.Color.popups.border, 1)
  readonly property bool themeStyled: configStore.layoutOwner !== "" || !!themeCardBorder.image
    || !!themeCardBorder.bevel && themeCardBorder.bevel.length > 0 || typeof Border.texture === "function" && !!Border.texture("popups")
  readonly property var themeLook: Object.assign({}, themeFileLook, { styled: themeStyled })
  FileView {
    id: themeLookFile
    path: root.stateHome + "/omarchy/current/theme/powerbar.toml"
    watchChanges: true
    printErrors: false
    onLoaded: root.themeFileLook = AppearanceModel.parseLook(text())
    onLoadFailed: root.themeFileLook = ({})
    onFileChanged: reload()
  }
  onThemeNameChanged: { themeLookFile.reload(); heal() }
  readonly property var appearance: AppearanceModel.resolve(AppearanceModel.appearanceOf(barConfig, themeName), themeName, themeLook)
  // The bar's config with the resolved values in the keys the drawing reads.
  readonly property var appearanceConfig: AppearanceModel.flatten(barConfig, themeName, themeLook)
  // Tooltips, the keyboard name card and the key legend. A tile they follow
  // draws them as Omarchy draws that kind of surface while it follows a theme
  // without a Powerbar look of its own, and like the bar once it is yours (or
  // the theme's Powerbar look): one look for every Powerbar surface.
  readonly property var overlayStyled: ({
    shape: appearance.scopes.shape !== "theme" || appearance.look.shape,
    surface: appearance.scopes.surface !== "theme" || appearance.look.surface,
    shadow: appearance.scopes.shadow !== "theme" || appearance.look.shadow
  })
  readonly property bool overlayShadow: overlayStyled.shadow && surfaceEffects.shadow
  // Room around an overlay for its shadow, inside its window.
  readonly property real overlayShadowPad: overlayShadow ? Math.ceil(surfaceEffects.shadowSize) : 0
  property var installedThemes: []
  // Themes come and go while the shell runs (omarchy-theme-set applies a new
  // one without a restart), so the list is read again before every prune;
  // pruning from a list read at startup would drop a theme installed since.
  property bool themesAgain: false
  function refreshThemes() {
    if (installedThemesProc.running) themesAgain = true
    else installedThemesProc.running = true
  }
  Process {
    id: installedThemesProc
    running: true
    onExited: if (root.themesAgain) { root.themesAgain = false; themesLater.restart() }
    command: ["bash", "-c", "ls -1 \"${OMARCHY_PATH:-/usr/share/omarchy}/themes\" \"$HOME/.config/omarchy/themes\" 2>/dev/null"]
    stdout: StdioCollector {
      onStreamFinished: {
        var lines = text.split("\n").map(function(l) { return l.trim() })
        // Both folders listed (ls heads each with "path:"), or nothing is
        // pruned: a partial list would drop themes that are still there.
        if (lines.filter(function(l) { return l.slice(-1) === ":" }).length !== 2) return
        var installed = lines.filter(function(l) { return l && l.slice(-1) !== ":" })
        root.installedThemes = installed
        root.heal({ installedThemes: installed })
      }
    }
  }
  // The current Omarchy theme, which a Light or Dark choice belongs to. A theme
  // switch replaces the file, so it is also read again when the colours change.
  property string themeName: ""
  FileView {
    id: themeNameFile
    path: root.stateHome + "/omarchy/current/theme.name"
    watchChanges: true
    printErrors: false
    onLoaded: root.themeName = String(text() || "").trim()
    onLoadFailed: root.themeName = ""
    // Edits still queued belong to the theme that goes: saved while the shell
    // holds its config.
    onFileChanged: { configStore.flush(); reload() }
  }
  readonly property var foregroundPair: AppearanceModel.textPair(themeForeground, themeContrastForeground)
  // Over a transparent bar (Omarchy's `bar.transparent`), the colour Omarchy
  // reads from the wallpaper, as its own bar does.
  readonly property bool wallpaperInk: !notchMode && useTransparentForeground && AppearanceModel.wallpaperText(mainSurfaceColor.a, foregroundChoice)
  property color barForeground: notchMode ? foregroundPair.light : textOn(wallpaperInk ? transparentForeground : themeForeground)
  // Whether the wallpaper turned the ink to the theme's other text colour:
  // drawers, menus and tooltips then turn their surface too (LOOK-156).
  readonly property bool inkFlipped: AppearanceModel.inkFlipped(wallpaperInk ? colorHex(transparentForeground) : "", colorHex(themeForeground))
  // Text Powerbar draws on those surfaces, `themeColor` in the theme's own.
  function overlayInk(themeColor) { return inkFlipped ? barForeground : AppearanceModel.overlayText(textOn(themeColor), barForeground, background) }
  // The chosen colour, or `themeColor` (the theme's own for that place) when
  // the choice is the theme's.
  function textOn(themeColor) {
    return foregroundChoice === "light" ? foregroundPair.light : foregroundChoice === "dark" ? foregroundPair.dark : themeColor
  }
  property bool foregroundAnimationEnabled: true
  property color background: Commons.Color.bar.background
  property color urgent: Commons.Color.bar.active

  // Omarchy's bar fades the text colour unless a switch asks for it at once;
  // with Animations off it never fades, here or in widgets (foregroundFades).
  readonly property bool foregroundFades: foregroundAnimationEnabled && animationsEnabled
  Behavior on barForeground { enabled: root.foregroundFades; ColorAnimation { duration: 420; easing.type: Easing.InOutCubic } }
  Behavior on background { enabled: root.animationsEnabled; ColorAnimation { duration: 420; easing.type: Easing.InOutCubic } }
  Behavior on urgent { enabled: root.animationsEnabled; ColorAnimation { duration: 420; easing.type: Easing.InOutCubic } }
  property var tooltipTarget: null
  property var pendingTooltipTarget: null
  property string tooltipText: ""
  property string pendingTooltipText: ""
  property bool tooltipShown: false
  property int tooltipRequest: 0
  property var activePopout: null
  property var barDragSource: null
  property var barDragDrop: null
  property string barDragSourceSurface: ""
  property var barDragSourceRect: null
  property var barDragWindow: null
  property var barDragScreen: null
  property url barDragImageUrl: ""
  property bool barDragImageReady: false
  property real barDragImageWidth: 0
  property real barDragImageHeight: 0
  property real barDragScreenX: 0
  property real barDragScreenY: 0
  // Where the pointer last was, to read the drop again when the bar changes
  // under a still pointer (an expansion opening or closing).
  property var barDragScene: null
  // The bar zone the drag is over, by its drop; "" off the bar or over a
  // drawer. An inline expansion holds only while the drag stays in its zone.
  readonly property string barDragZone: {
    var d = barDragDrop
    if (!barDragSource || !d) return ""
    if (d.handle) return d.managedZone || ""
    if (d.source) return barDragSource.region || ""
    if (d.slot) return d.slot.drawerHost ? "" : d.slot.region || ""
    return d.zone || ""
  }
  // The dots holding the drop, and where they were when they took it.
  property var barDragHandleHeld: null
  // The drop shown lands the widget On demand (behind the zone's dots).
  readonly property bool barDragLandsOnDemand: {
    var d = barDragDrop, source = barDragSource
    if (!source || !d || !d.slot || d.into || d.slot.drawerHost) return false
    return barGapOnDemand(d.slot, d.after, source)
  }
  function refreshIconDrag() {
    if (barDragSource && barDragScene) updateIconDrag(barDragScene, barDragSource)
  }
  property real barDragOffsetX: 0
  property real barDragOffsetY: 0
  // Release settle: a committed drop rebuilds every slot, so the captured
  // image glides from the pointer into the new slot while that slot stays
  // hidden. Without this the icon vanishes on release and pops in later.
  property bool barDragSettling: false
  property int barDragSettleEpoch: 0
  property string barDragSettleKey: ""
  property var barDragSettleWindow: null
  property var barDragSettleItem: null
  property bool barDragSettleFade: false
  property real barDragSettleFromX: 0
  property real barDragSettleFromY: 0
  property real barDragSettleProgress: 0
  // Local point on barDragSettleItem where the image centre lands; null centres it.
  property var barDragSettleLocal: null
  // A drop whose commit waits until the image has glided into its preview gap.
  property var barDragPendingDrop: null
  property int barDragSettleDuration: dragSettleDuration
  readonly property int dragSettleDuration: 180
  readonly property int dragSettleCorrectionDuration: 90
  readonly property bool dragMotionActive: !!barDragSource || barDragSettling
  NumberAnimation {
    id: dragSettleAnimation
    target: root
    property: "barDragSettleProgress"
    from: 0
    to: 1
    duration: root.barDragSettleDuration
    easing.type: Easing.OutCubic
    onFinished: root.finishDragSettleAnimation()
  }
  readonly property var dragPreview: {
    var source = barDragSource
    var drop = barDragDrop
    var surface = "", key = "", after = false
    if (drop && drop.slot) {
      key = drop.slot.instanceKey
      surface = root.dragSurfaceForSlot(drop.slot)
      after = drop.after === true
    } else if (drop && drop.drawer) {
      surface = root.dragSurfaceForDrawer(drop.drawer)
    } else if (drop && drop.zone) {
      surface = "bar:" + drop.zone
    } else if (drop && drop.managedZone) {
      surface = "managed:" + drop.managedZone
    } else if (drop && drop.source && source) {
      key = source.instanceKey
      surface = barDragSourceSurface
    }
    return { ready: !!source && barDragImageReady, sourceKey: source ? source.instanceKey : "", into: !!drop && drop.into === true,
      sourceSurface: barDragSourceSurface, targetKey: key, targetSurface: surface, after: after,
      self: !!drop && drop.source === true }
  }
  // The gap a drag opens is the dragged widget's own landing size: its cell
  // plus a gutter (Equal slots) or its glyph plus a gap (Equal gaps).
  // The commit clears the source before the released icon has settled, so the
  // settle keeps its landing size: the gap and the slot that replaces it stay
  // the same length, and the island never swells and shrinks back.
  property real barDragSettleLanding: 0
  readonly property real dragLandingExtent: barDragSource && barDragSource.landingExtent > 0 ? barDragSource.landingExtent
    : barDragSettling && barDragSettleLanding > 0 ? barDragSettleLanding : 0
  readonly property real dragGapWidth: !vertical && dragLandingExtent > 0 ? dragLandingExtent
    : Math.max(barSize, barDragImageWidth) + cellTokens.gutter
  readonly property real dragGapHeight: vertical && dragLandingExtent > 0 ? dragLandingExtent
    : Math.max(barSize, barDragImageHeight) + cellTokens.gutter
  property bool barMoveActive: false
  property string barMoveCandidate: ""
  property var barMoveWindow: null
  property var barMoveScreen: null
  property var clickTargets: []
  property var moduleSlots: []
  property var pluginBarApis: ({})
  property var pluginObjectOwners: []

  Component {
    id: pluginBarApiComponent
    PluginBarApi { }
  }

  PluginApiSync {
    id: apiSync
    apis: root.pluginBarApis
    popout: root.activePopout
    layoutJSON: JSON.stringify(root.layoutConfig || {})
    owns: function(id, target) { return root.pluginOwnsBarObject(id, target) }
  }

  function bindPluginBarApi(api) {
    if (!api) return
    api.foreground = Qt.binding(function() { return root.foreground })
    api.barForeground = Qt.binding(function() { return root.barForeground })
    api.background = Qt.binding(function() { return root.background })
    api.urgent = Qt.binding(function() { return root.urgent })
    api.fontFamily = Qt.binding(function() { return root.fontFamily })
    api.position = Qt.binding(function() { return root.position })
    api.vertical = Qt.binding(function() { return root.vertical })
    api.barSize = Qt.binding(function() { return root.barSize })
    api.transparent = Qt.binding(function() { return root.transparent })
    api.foregroundAnimationEnabled = Qt.binding(function() { return root.foregroundFades })
    // Only an Omarchy since r9881 has these.
    if ("barHidden" in api) api.barHidden = Qt.binding(function() { return root.barHidden })
    if ("sessionLocked" in api) api.sessionLocked = Qt.binding(function() { return root.sessionLocked })
    // Omarchy r7830 dropped these from the plugin bar API.
    if ("centerSectionRevealHeld" in api) {
      api.centerSectionRevealHeld = Qt.binding(function() { return root.centerSectionRevealHeld })
      api._centerHoverRevealSuppressed = Qt.binding(function() { return root.centerHoverRevealSuppressed })
    }
    apiSync.initialize(api)
  }

  function pluginObjectRecord(target) {
    for (var i = 0; i < pluginObjectOwners.length; i++) {
      var record = pluginObjectOwners[i]
      if (record && record.target === target) return record
    }
    return null
  }

  function markPluginObject(pluginId, target, role) {
    var key = String(pluginId || "")
    if (!key || !target) return false
    var record = root.pluginObjectRecord(target)
    if (record && record.pluginId !== key) return false
    if (record && record[role] === true) return true
    var next = []
    for (var i = 0; i < pluginObjectOwners.length; i++) {
      var existing = pluginObjectOwners[i]
      if (!existing || existing.target !== target) next.push(existing)
    }
    var updated = record || { target: target, pluginId: key, clickTarget: false, popout: false }
    updated[role] = true
    next.push(updated)
    pluginObjectOwners = next
    return true
  }

  function unmarkPluginObject(pluginId, target, role) {
    var key = String(pluginId || "")
    var next = []
    for (var i = 0; i < pluginObjectOwners.length; i++) {
      var record = pluginObjectOwners[i]
      if (!record || record.target !== target || record.pluginId !== key) {
        next.push(record)
        continue
      }
      record[role] = false
      if (record.clickTarget || record.popout) next.push(record)
    }
    pluginObjectOwners = next
  }

  function pluginOwnsBarObject(pluginId, target) {
    var record = target ? root.pluginObjectRecord(target) : null
    return !!record && record.pluginId === String(pluginId || "")
  }

  function pluginClickTargets(pluginId) { return apiSync.targets[pluginId] || [] }

  function registerPluginClickTarget(pluginId, target) {
    if (!root.markPluginObject(pluginId, target, "clickTarget")) return
    root.registerClickTarget(target)
    apiSync.addTarget(pluginId, target)
  }

  function unregisterPluginClickTarget(pluginId, target) {
    if (!root.pluginOwnsBarObject(pluginId, target)) return
    root.unregisterClickTarget(target)
    apiSync.removeTarget(pluginId, target)
    root.unmarkPluginObject(pluginId, target, "clickTarget")
  }

  function requestPluginPopout(pluginId, owner) {
    if (!root.markPluginObject(pluginId, owner, "popout")) return
    root.requestPopout(owner)
  }

  function releasePluginPopout(pluginId, owner) {
    if (!root.pluginOwnsBarObject(pluginId, owner)) return
    root.releasePopout(owner)
    root.unmarkPluginObject(pluginId, owner, "popout")
  }

  function pluginBarApiFor(pluginId, moduleName, registered) {
    var key = String(pluginId || "")
    if (!key) return null

    var pluginShell = null
    if (registered && root.shell && typeof root.shell.pluginShellForId === "function") {
      // Only the trusted built-in bar receives ShellRoot and can request a
      // service-capable facade for the widget it is instantiating.
      pluginShell = root.shell.pluginShellForId(moduleName)
    } else if (root.shell && typeof root.shell.pluginShellForBarEntry === "function") {
      // Replacement bars receive a service-less entry facade. Giving an
      // untrusted bar a generic facade factory would let it retrieve another
      // third-party plugin's live service object.
      pluginShell = root.shell.pluginShellForBarEntry(key, moduleName)
    }

    if (pluginBarApis[key]) {
      pluginBarApis[key].shell = pluginShell
      return pluginBarApis[key]
    }

    var api = pluginBarApiComponent.createObject(null, {
      pluginId: key,
      moduleName: String(moduleName || ""),
      shell: pluginShell,
      _showTooltip: function(target, text) { root.showTooltip(target, text) },
      _hideTooltip: function(target) { root.hideTooltip(target) },
      _registerClickTarget: function(target) { root.registerPluginClickTarget(key, target) },
      _unregisterClickTarget: function(target) { root.unregisterPluginClickTarget(key, target) },
      _requestPopout: function(owner) { root.requestPluginPopout(key, owner) },
      _releasePopout: function(owner) { root.releasePluginPopout(key, owner) },
      _switchPanelFrom: function(owner, direction) { return root.switchPanelFrom(owner, direction) },
      _notePopoutCard: function(card) { root.notePopoutCard(card) },
      _popoutCardFor: function(owner) { return root.popoutCardFor(owner) },
      _targetBelongsToWindow: function(target, window) { return root.targetBelongsToWindow(target, window) },
      _moduleWidgets: function(requestedId) {
        return String(requestedId || "") === String(moduleName || "")
          ? root.moduleWidgets(moduleName) : []
      },
      _run: function(command) { root.run(command) },
      _setCenterHoverRevealSuppressed: function(value) {
        root.centerHoverRevealSuppressed = !!value
      }
    })
    if (!api) return null
    root.bindPluginBarApi(api)

    var next = ({})
    for (var id in pluginBarApis) next[id] = pluginBarApis[id]
    next[key] = api
    pluginBarApis = next
    return api
  }

  function pluginBarApiUsed(pluginId) {
    for (var i = 0; i < moduleSlots.length; i++) {
      var slot = moduleSlots[i]
      if (slot && slot.pluginApiId === pluginId) return true
    }
    return false
  }

  function releasePluginObjects(pluginId) {
    var owned = pluginObjectOwners.slice()
    for (var i = 0; i < owned.length; i++) {
      var record = owned[i]
      if (!record || record.pluginId !== pluginId) continue
      if (record.clickTarget) { root.unregisterClickTarget(record.target); apiSync.removeTarget(pluginId, record.target) }
      if (record.popout && root.activePopout === record.target) root.releasePopout(record.target)
    }
    pluginObjectOwners = pluginObjectOwners.filter(function(record) {
      return record && record.pluginId !== pluginId
    })
  }

  function prunePluginBarApis() {
    var next = ({})
    for (var id in pluginBarApis) {
      var api = pluginBarApis[id]
      if (root.pluginBarApiUsed(id)) {
        next[id] = api
        continue
      }
      root.releasePluginObjects(id)
      apiSync.forget(id)
      if (api && typeof api.destroy === "function") api.destroy()
    }
    pluginBarApis = next
  }

  onModuleSlotsChanged: Qt.callLater(prunePluginBarApis)

  Component.onDestruction: {
    // Deferred work that writes stops here: the host invalidates this
    // context before the object goes, and nothing may write after it.
    themesLater.stop()
    configStore.retire()
    // A theme that arranges the bar takes it from Powerbar: take it back.
    Quickshell.execDetached(["bash", pluginDir + "/ThemeKeep.sh", barId])
    for (var id in pluginBarApis) {
      root.releasePluginObjects(id)
      if (pluginBarApis[id] && typeof pluginBarApis[id].destroy === "function")
        pluginBarApis[id].destroy()
    }
    pluginBarApis = ({})
  }

  function registerClickTarget(target) {
    if (!target || clickTargets.indexOf(target) !== -1) return
    var next = clickTargets.slice()
    next.push(target)
    clickTargets = next
    var watch = target.powerbarPlaceholder === true ? null : targetWatchFactory.createObject(root, { target: target })
    if (watch) targetWatches.push({ target: target, watch: watch })
    if (!attachTarget(target)) { pendingTargets.push(target); Qt.callLater(resolvePendingTargets) }
  }

  function unregisterClickTarget(target) {
    if (clickTargets.indexOf(target) < 0) return
    targetWatches = targetWatches.filter(function(record) {
      if (record.target !== target) return true
      record.watch.target = null
      record.watch.destroy()
      return false
    })
    targetSlots = targetSlots.filter(function(record) {
      if (record.target !== target) return true
      detachTarget(record.slot, target)
      return false
    })
    pendingTargets = pendingTargets.filter(function(t) { return t !== target })
    var next = clickTargets.filter(function(item) { return item !== target })
    clickTargets = next
  }

  function registerModuleSlot(slot) {
    if (!slot || moduleSlots.indexOf(slot) !== -1) return
    var next = moduleSlots.slice()
    next.push(slot)
    slotCopies[slot.instanceKey] = (slotCopies[slot.instanceKey] || []).concat([slot])
    slot.activityUntil = activityDeadlines[slot.instanceKey] || 0
    moduleSlots = next
    Qt.callLater(resolvePendingTargets)
  }

  function unregisterModuleSlot(slot) {
    var copies = (slotCopies[slot.instanceKey] || []).filter(function(item) { return item !== slot })
    if (copies.length) slotCopies[slot.instanceKey] = copies
    else delete slotCopies[slot.instanceKey]
    var next = moduleSlots.filter(function(item) { return item !== slot })
    moduleSlots = next
  }

  function debugBarGeometry() {
    var out = []
    for (var i = 0; i < moduleSlots.length; i++) {
      var slot = moduleSlots[i]
      if (!slot || !slot.activeItem) continue
      var point = { x: slot.x, y: slot.y }
      try {
        point = slot.mapToItem(null, 0, 0)
      } catch (e) {
      }
      out.push({
        id: slot.moduleName,
        section: slot.region,
        list: slot.drawnList,
        x: Math.round(point.x),
        y: Math.round(point.y),
        width: Math.round(slot.width),
        height: Math.round(slot.height),
        visible: slot.visible === true && slot.width > 0 && slot.height > 0,
        itemVisible: slot.activeItem.visible === true,
        itemWidth: Math.round(slot.activeItem.implicitWidth || 0),
        itemHeight: Math.round(slot.activeItem.implicitHeight || 0)
      })
    }
    return out
  }

  function targetWindow(target) {
    return target && target.powerbarRetainedSlot === true && target.homeWindow
      ? target.homeWindow : target && target.QsWindow ? target.QsWindow.window : null
  }

  function targetBelongsToWindow(target, window) {
    return !!target && !!window && targetWindow(target) === window
  }

  function slotWindow(slot) {
    if (!slot) return null
    return slot.homeWindow || targetWindow(slot.activeItem) || targetWindow(slot)
  }

  function sameWindow(left, right) {
    if (!left || !right) return false
    if (left === right) return true
    return !!left.screen && !!right.screen && !!left.screen.name && !!right.screen.name && left.screen.name === right.screen.name
  }

  function targetTooltipHovered(target) {
    return TooltipModel.cardHovered(target, barKeysItem.here && target === barKeysItem.cardTarget, !!barDragSource)
  }

  // Once a tooltip has been read, its neighbours along the bar show at once.
  property real tooltipWarmUntil: 0
  // A tooltip or card already up moves to its next target as the same popup,
  // resized and placed anew (each bar window re-anchors it on the target's
  // change). Closing it and opening another would leave the compositor
  // fading the old one out where it was, a ghost beside the new one.
  function moveTooltip(target, text) {
    tooltipTimer.stop()
    tooltipLinger.stop()
    pendingTooltipTarget = null
    pendingTooltipText = ""
    tooltipTarget = target
    tooltipText = text
  }
  function clearTooltip() {
    tooltipLinger.stop()
    if (tooltipShown) tooltipWarmUntil = Date.now() + 800
    tooltipTimer.stop()
    pendingTooltipTarget = null
    pendingTooltipText = ""
    tooltipTarget = null
    tooltipText = ""
    tooltipShown = false
  }

  function clearBarDrag(discard) {
    // Interrupting a glide (a new press, a cancel) still applies the drop the
    // user already made. A source destroyed mid-glide (`discard`) left the
    // layout under an outside change: its drop is dropped, never written from
    // inside the rebuild that is destroying it.
    if (discard) barDragPendingDrop = null
    else commitPendingDrop()
    springOpen.stop()
    springClose.stop()
    springGroupSlot = null
    springOpenedDrawer = null
    barDragSource = null
    barDragScene = null
    barDragHandleHeld = null
    barDragSourceSurface = ""
    barDragSourceRect = null
    barDragWindow = null
    barDragScreen = null
    barDragImageUrl = ""
    barDragImageReady = false
    barDragImageLabelled = false
    barDragImageFromCell = false
    barDragImageWidth = 0
    barDragImageHeight = 0
    barDragDrop = null
    barDragScreenX = 0
    barDragScreenY = 0
    barDragOffsetX = 0
    barDragOffsetY = 0
    dragSettleAnimation.stop()
    barDragSettleEpoch++
    barDragSettling = false
    barDragSettleKey = ""
    barDragSettleWindow = null
    barDragSettleItem = null
    barDragSettleLocal = null
    barDragSettleFade = false
    barDragSettleProgress = 0
    barDragSettleDuration = dragSettleDuration
    barDragSettleLanding = 0
  }

  function windowScreenPoint(scenePoint, window) {
    var x = scenePoint ? scenePoint.x : 0
    var y = scenePoint ? scenePoint.y : 0
    if (!window || !window.screen) return { x: x, y: y }

    if (root.position === "bottom")
      y += Math.max(0, window.screen.height - window.height)
    else if (root.position === "right")
      x += Math.max(0, window.screen.width - window.width)

    return { x: x, y: y }
  }

  function barDragScreenPoint(scenePoint) {
    return windowScreenPoint(scenePoint, barDragWindow)
  }

  // Split the screen along its diagonals (in normalized space, so widescreens
  // don't bias toward left/right): whichever triangle holds the cursor names
  // the candidate edge.
  function nearestScreenEdge(point, screen) {
    var nx = screen.width > 0 ? Util.clamp(point.x / screen.width, 0, 1) : 0.5
    var ny = screen.height > 0 ? Util.clamp(point.y / screen.height, 0, 1) : 0.5

    var edge = "top"
    var best = ny
    if (1 - ny < best) { edge = "bottom"; best = 1 - ny }
    if (nx < best) { edge = "left"; best = nx }
    if (1 - nx < best) { edge = "right"; best = 1 - nx }
    return edge
  }

  function beginBarMove(window) {
    barMoveWindow = window
    barMoveScreen = window ? window.screen : null
    barMoveCandidate = position
    barMoveActive = true
  }

  function updateBarMove(screenPoint) {
    if (!barMoveActive || !barMoveScreen) return
    barMoveCandidate = nearestScreenEdge(screenPoint, barMoveScreen)
    motion("barmove", FrameLogModel.WATCH_MS.barmove)
  }

  function clearBarMove() {
    barMoveActive = false
    barMoveCandidate = ""
    barMoveWindow = null
    barMoveScreen = null
  }

  function finishBarMove() {
    var edge = barMoveCandidate
    if (!barMoveActive || !edge || edge === position) {
      clearBarMove()
      return
    }

    clearBarMove()
    setBarPosition(edge)
  }

  function setBarPosition(value) {
    var next = normalizePosition(value)
    if (root.canWriteConfig()) {
      root.writeConfig(function(config) {
        if (!Util.isPlainObject(config.bar)) config.bar = {}
        config.bar.position = next
      })
    } else {
      root.position = next
    }
  }

  // The image is the widget's own look. A menu row also holds the name, which
  // the ghost adds itself where a menu wants it, so a row that shows the
  // widget gives just the widget (the grab offset moves with it).
  property bool barDragImageLabelled: false
  // The image is a drawer member's whole cell, not just the widget.
  property bool barDragImageFromCell: false
  function captureBarDragGhost(slot) {
    var host = slot ? slot.drawerHost : null
    var item = !slot ? null : host && !(host.labelled && host.showNative) ? host : slot.presentationItem
    barDragImageUrl = ""
    barDragImageReady = false
    barDragImageLabelled = !!host && item === host && host.labelled === true
    barDragImageFromCell = !!host && item === host
    if (!item || typeof item.grabToImage !== "function") return

    var grabWidth = Math.max(1, Math.ceil(item.width || item.implicitWidth || slot.width || 1))
    var grabHeight = Math.max(1, Math.ceil(item.height || item.implicitHeight || slot.height || 1))
    if (host && item === slot.presentationItem) {
      barDragOffsetX = DragModel.grabOffset(barDragOffsetX - item.x, grabWidth)
      barDragOffsetY = DragModel.grabOffset(barDragOffsetY - item.y, grabHeight)
    }
    item.grabToImage(function(result) {
      if (root.barDragSource !== slot || !result || !result.url) return
      root.barDragImageWidth = grabWidth
      root.barDragImageHeight = grabHeight
      root.barDragImageUrl = result.url
    }, Qt.size(grabWidth, grabHeight))
  }

  function dragSurfaceForDrawer(drawer) {
    return drawer.groupId ? "group:" + drawer.groupId : "managed:" + drawer.zone
  }

  function dragSurfaceForSlot(slot) {
    if (!slot.drawerHost) return "bar:" + slot.region
    var window = root.slotWindow(slot)
    return window && window.managedDrawer ? root.dragSurfaceForDrawer(window.managedDrawer) : ""
  }

  function beginIconDrag(slot, window, scenePoint, offsetX, offsetY) {
    if (root.barDragSettling) root.clearBarDrag()
    if (!slot || !window || root.barDragSource) return false
    root.barDragWindow = window
    root.barDragScreen = window.screen
    root.barDragSourceSurface = root.dragSurfaceForSlot(slot)
    var visual = slot.drawerHost || slot
    var origin = visual.mapToItem(null, 0, 0)
    root.barDragSourceRect = { x: origin.x, y: origin.y,
      width: visual.width, height: visual.height }
    root.barDragOffsetX = offsetX
    root.barDragOffsetY = offsetY
    root.barDragSource = slot
    // A pointer drag ends keyboard use of an open drawer: it stops holding the
    // keyboard (and the outside-click grab), and closes on hover like any
    // other. Kept open after a drop, it no longer swallows the next click.
    var owner = root.managedOwner
    if (owner && owner.keyboardMode) { owner.keyboardMode = false; owner.cursorActive = false }
    // A group's own drawer hangs off the icon being moved: it closes.
    if (owner && slot.groupHeader && owner.groupId && owner.groupId === slot.entry.powerbarGroupId) owner.close("immediate")
    root.captureBarDragGhost(slot)
    root.hideTooltip(slot.activeItem, true)
    root.updateIconDrag(scenePoint, slot)
    return true
  }

  // A drag resting on a group icon opens that group's drawer, so the widget
  // can be dropped among its members; leaving both closes it again.
  property var springGroupSlot: null
  property var springOpenedDrawer: null
  Timer {
    id: springOpen
    interval: 400
    onTriggered: {
      var slot = root.springGroupSlot
      var window = slot ? root.slotWindow(slot) : null
      if (!root.barDragSource || !window || !window.managedDrawer) return
      window.managedDrawer.openGroup(slot.entry.powerbarGroupId, slot, false)
      root.springOpenedDrawer = window.managedDrawer
    }
  }
  // The spring-opened drawer stays while the pointer is on the group icon, in
  // the drawer, or crossing between them; otherwise it closes after a short
  // grace, so a pointer drifting on its way to the drawer does not lose it.
  Timer {
    id: springClose
    interval: 450
    onTriggered: {
      var drawer = root.springOpenedDrawer
      root.springOpenedDrawer = null
      if (drawer && drawer.opened) drawer.close()
    }
  }
  function onSpringPath(drawer, scenePoint) {
    if (!drawer || !drawer.opened || !scenePoint) return false
    var p = drawer.mapFromItem(null, scenePoint.x, scenePoint.y)
    var reach = drawer.gap + root.metricsOf(drawer.hostWindow).extent + Style.space(8)
    var margin = Style.space(12)
    return root.vertical
      ? p.y >= -margin && p.y <= drawer.height + margin && p.x >= -reach && p.x <= drawer.width + reach
      : p.x >= -margin && p.x <= drawer.width + margin && p.y >= -reach && p.y <= drawer.height + reach
  }
  // A drag resting on a zone's dots opens the zone the way the dots do: in
  // the bar (inline mode), or its drawer. Dropping on the dots themselves
  // makes the widget On demand there.
  property string springHandleZone: ""
  Timer {
    id: springHandle
    interval: 400
    onTriggered: {
      var token = root.springHandleZone, zone = token.split(":")[0]
      var window = root.barDragWindow
      if (!root.barDragSource || !zone || !window) return
      if (root.onDemandInline) {
        window.inlineEnter(token, true)
        // A zone that can't expand opens its drawer; it closes like a group's.
        if (window.managedDrawer && window.managedDrawer.opened && window.managedDrawer.zone === zone) root.springOpenedDrawer = window.managedDrawer
      } else if (window.managedDrawer) {
        window.managedDrawer.openZone(root.onDemandMenu ? token : zone, false)
        root.springOpenedDrawer = window.managedDrawer
      }
    }
  }
  function updateSpringGroup(drop, source, overGroup, scenePoint) {
    var canSpring = source && !source.groupHeader && !source.drawerHost
    var target = canSpring && overGroup ? overGroup : null
    if (target !== springGroupSlot) {
      springGroupSlot = target
      if (target) springOpen.restart()
      else springOpen.stop()
    }
    var handleZone = source && !source.drawerHost && drop && drop.handle ? drop.handleToken : ""
    if (handleZone !== springHandleZone) {
      springHandleZone = handleZone
      if (handleZone) springHandle.restart()
      else springHandle.stop()
    }
    var drawer = springOpenedDrawer
    if (!drawer) return
    var keep = !!target || !!handleZone || onSpringPath(drawer, scenePoint)
      || (drop && (drop.drawer === drawer || (drop.slot && drop.slot.drawerHost)))
    if (keep) springClose.stop()
    else if (!springClose.running) springClose.start()
  }
  function groupSlotAt(scenePoint, source) {
    var window = root.slotWindow(source) || root.barDragWindow
    return (window && window.moduleItems || []).find(function(slot) {
      if (!slot || !slot.groupHeader || !slot.mainVisible || !root.sameWindow(root.slotWindow(slot), window)) return false
      var p = slot.mapFromItem(null, scenePoint.x, scenePoint.y)
      return p.x >= 0 && p.y >= 0 && p.x < slot.width && p.y < slot.height
    }) || null
  }

  function updateIconDrag(scenePoint, slot) {
    if (root.barDragSource !== slot) return
    root.barDragScene = { x: scenePoint.x, y: scenePoint.y }
    root.motion("drag", root.dragMotionDuration)
    var screenPoint = root.barDragScreenPoint(scenePoint)
    root.barDragScreenX = screenPoint.x
    root.barDragScreenY = screenPoint.y
    var drop = root.moduleDropAtScene(scenePoint, slot)
    root.holdHandle(drop)
    root.updateSpringGroup(drop, slot, root.groupSlotAt(scenePoint, slot), scenePoint)
    var old = root.barDragDrop
    if (old && drop && old.source === drop.source && old.slot === drop.slot && old.after === drop.after &&
        old.drawer === drop.drawer && old.zone === drop.zone && old.managedZone === drop.managedZone && old.handle === drop.handle && old.handleToken === drop.handleToken && old.into === drop.into) return
    root.barDragDrop = drop
  }

  function holdHandle(drop) {
    var window = root.barDragWindow
    var handle = drop && drop.handle && window ? window.foldHandles.find(function(h) {
      return h && h.shown && h.visible && h.inlineToken === drop.handleToken
    }) : null
    if (!handle) { barDragHandleHeld = null; return }
    if (barDragHandleHeld && barDragHandleHeld.handle === handle) return
    var a = handle.mapToItem(window.contentItem, 0, 0), b = handle.mapToItem(window.contentItem, handle.width, handle.height)
    barDragHandleHeld = { handle: handle, x1: Math.min(a.x, b.x), y1: Math.min(a.y, b.y), x2: Math.max(a.x, b.x), y2: Math.max(a.y, b.y) }
  }

  // Every pointer drag ends here: its release lands or, when the window
  // loses the pointer in the same turn, cancels (DRAG-77). after: the
  // caller's own clean-up, run once the outcome is applied.
  function releaseIconDrag(scenePoint, slot, after) {
    if (root.barDragSource !== slot) { if (after) after(); return }
    dragRelease.release(scenePoint, slot, after)
  }
  DragRelease {
    id: dragRelease
    onLanded: function(point, slot) { root.finishIconDrag(point, slot) }
    onLeft: function(point, slot) { if (root.barDragSource === slot) root.cancelIconDrag("left") }
  }

  function finishIconDrag(scenePoint, slot) {
    if (root.barDragSource !== slot) return false
    // The drop the preview shows: recomputing at release read a layout the open
    // gap had already shifted, so the icon could land beside the gap it glided
    // into and then slide to where it was committed.
    var drop = root.barDragDrop || root.moduleDropAtScene(scenePoint, slot)
    var predicted = drop && !drop.source && root.canSettleDrag() ? root.predictDropSettle(slot, drop) : null
    if (predicted) {
      // Glide into the open preview gap first and commit once the image has
      // landed. The commit rebuilds every slot synchronously, so committing at
      // release held the image frozen where the pointer let go.
      root.beginDragSettle(slot, scenePoint, true)
      root.barDragPendingDrop = { slot: slot, drop: drop }
      root.barDragSettleItem = predicted.item
      root.barDragSettleLocal = predicted.local
      root.barDragSettleFade = predicted.fade
      dragSettleAnimation.restart()
      return true
    }
    // A drop into an open gap on the bar swaps the gap for the slot in one
    // frame, as a glided drop does; a cancelled drag still eases back.
    var handover = !!drop && !drop.source && !drop.into && ((!!drop.slot && !drop.slot.drawerHost) || !!drop.zone)
    if (handover) root.dragHandover = true
    root.beginDragSettle(slot, scenePoint, false)
    var changed = false
    try {
      changed = drop ? root.dropBarModuleAtTarget(slot, drop) : false
    } finally {
      if (handover) Qt.callLater(function() { root.dragHandover = false })
    }
    if (!root.barDragSettling) return changed
    // The commit rebuilds the Repeaters synchronously; the settle target is
    // looked up once the new delegates exist and the drawer has closed.
    var epoch = root.barDragSettleEpoch
    Qt.callLater(function() { if (root.barDragSettleEpoch === epoch) root.resolveDragSettle(false) })
    return changed
  }

  // Esc during a pointer drag (DRAG-42), or a release the window lost the
  // pointer right after (DRAG-77): the drop is forgotten and the image
  // glides back as for a release outside; a release that follows finds no
  // drag of its own and does nothing.
  function cancelIconDrag(why) {
    var slot = root.barDragSource
    if (!slot || root.barDragSettling) return false
    root.ev("drag", "cancel " + (why || "esc"))
    springOpen.stop()
    springHandle.stop()
    root.barDragDrop = null
    var scene = root.barDragScene || { x: 0, y: 0 }
    root.beginDragSettle(slot, scene, false)
    if (!root.barDragSettling) return true
    var epoch = root.barDragSettleEpoch
    Qt.callLater(function() { if (root.barDragSettleEpoch === epoch) root.resolveDragSettle(false) })
    return true
  }

  function canSettleDrag() {
    return root.animationsEnabled && root.barDragImageReady && String(root.barDragImageUrl) !== ""
  }

  // Release the gesture but keep the captured image. Settling is set before the
  // source is cleared so the ghost layer surface is never unmapped in between.
  // keepPreview leaves the drop gap open while the image glides into it.
  function beginDragSettle(slot, scenePoint, keepPreview) {
    if (!root.canSettleDrag()) {
      root.clearBarDrag()
      return
    }
    var screenPoint = root.barDragScreenPoint(scenePoint)
    root.barDragSettleEpoch++
    root.barDragSettleFromX = screenPoint.x - root.barDragOffsetX
    root.barDragSettleFromY = screenPoint.y - root.barDragOffsetY
    root.barDragSettleKey = slot.instanceKey
    root.barDragSettleWindow = root.slotWindow(slot) || root.barDragWindow
    root.barDragSettleItem = null
    root.barDragSettleLocal = null
    root.barDragSettleFade = false
    root.barDragSettleProgress = 0
    root.barDragSettleDuration = root.dragSettleDuration
    root.barDragSettleLanding = root.dragLandingExtent
    root.barDragSettling = true
    if (keepPreview) return
    root.barDragSource = null
    root.barDragDrop = null
  }

  // Where the released image lands before the layout commits: the centre the
  // dragged icon will occupy inside a main-bar gap, or the group icon it joins.
  // Returns null for drops whose destination has no open gap to aim at.
  function predictDropSettle(sourceSlot, drop) {
    var target = drop.slot
    if (drop.into && target) return { item: target.presentationItem, local: null, fade: true }
    // A drawer's gaps glide and commit the same way (ManagedDrawer.landingPoint).
    var host = target ? target.drawerHost : null
    var drawerTarget = host && host.hostDrawer ? host.hostDrawer : !target && drop.drawer ? drop.drawer : null
    if (drawerTarget && drawerTarget.opened) {
      var p = drawerTarget.landingPoint(sourceSlot, host || null)
      return { item: p.item, local: p.local, fade: false }
    }
    if (!target || target.drawerHost) return null
    var start = drop.after === true ? target.cellExtent : 0
    var centre = start + sourceSlot.inkShift + (root.vertical ? sourceSlot.naturalHeight : sourceSlot.naturalWidth) / 2
    var local = root.vertical
      ? { x: target.width / 2, y: centre }
      : { x: centre, y: target.height / 2 }
    return { item: target, local: local, fade: false }
  }

  // The open gap and the slot that takes its place are the same length at the
  // same spot, so the commit swaps them in one frame. Easing the gap out while
  // the slot eased in slid the icon when the gap trailed the icon before it.
  property bool dragHandover: false
  function commitPendingDrop() {
    var pending = barDragPendingDrop
    if (!pending) return false
    barDragPendingDrop = null
    dragHandover = true
    try {
      barDragSource = null
      barDragDrop = null
      return dropBarModuleAtTarget(pending.slot, pending.drop)
    } catch (e) {
      console.warn("powerbar: a drop failed and the widget stayed where it was: " + e)
      return false
    } finally {
      Qt.callLater(function() { root.dragHandover = false })
    }
  }

  function finishDragSettleAnimation() {
    if (!root.barDragPendingDrop || root.barDragSettleFade) {
      root.clearBarDrag()
      return
    }
    // Freeze the image where it landed; the gap it tracked is rebuilt by the commit.
    var landed = root.dragSettleFrame(1)
    root.barDragSettleFromX = landed.x
    root.barDragSettleFromY = landed.y
    root.barDragSettleItem = null
    root.barDragSettleLocal = null
    root.barDragSettleProgress = 0
    root.commitPendingDrop()
    var epoch = root.barDragSettleEpoch
    Qt.callLater(function() { if (root.barDragSettleEpoch === epoch) root.resolveDragSettle(true) })
  }

  // correction: the image already sits on its predicted spot, so only nudge it
  // onto the committed slot, or hand off at once when it is already there.
  function resolveDragSettle(correction) {
    if (!root.barDragSettling) return
    var window = root.barDragSettleWindow
    var slots = (window && window.moduleItems || []).filter(function(candidate) {
      return candidate && candidate.visible && root.sameWindow(root.slotWindow(candidate), window)
    })
    var owner = root.groupFor(root.barDragSettleKey)
    var choice = DragModel.settleTarget(slots.map(function(candidate) {
      return { key: candidate.instanceKey, drawer: !!candidate.drawerHost,
        shown: candidate.mainVisible }
    }), root.barDragSettleKey, owner ? GroupsModel.groupKey(owner.id) : "")
    var target = slots[choice.index] || null
    // A delegate the commit just made sits where its Grid has not placed it
    // yet (positioners lay out at the next polish); measured there, the image
    // stood frozen through a correction glide over a distance that was never
    // real (drag-edit.md DRAG-41).
    // A drawer member's row sits in the drawer's own positioner: laid out too.
    var row = target && target.drawerHost
    for (var host of [target, row]) for (var p = host; p; p = p.parent) if (typeof p.forceLayout === "function") p.forceLayout()
    // Into a menu row that shows the widget, the image lands on the widget.
    root.barDragSettleItem = !target ? null : row && !(row.labelled && row.showNative) ? row : target.presentationItem
    root.barDragSettleLocal = null
    root.barDragSettleFade = choice.fade
    if (correction) {
      var end = root.dragSettleFrame(1)
      if (choice.fade || Math.abs(end.x - root.barDragSettleFromX) + Math.abs(end.y - root.barDragSettleFromY) < 2) {
        root.clearBarDrag()
        return
      }
      root.barDragSettleDuration = root.dragSettleCorrectionDuration
    }
    dragSettleAnimation.restart()
  }

  // Evaluated every animation frame, so the image follows a slot that is still
  // sliding into place (a cancelled source regaining its width, for example).
  function dragSettleFrame(progress) {
    var from = { x: root.barDragSettleFromX, y: root.barDragSettleFromY }
    var to = null
    var item = root.barDragSettleItem
    if (item) {
      try {
        var window = root.targetWindow(item) || root.barDragSettleWindow
        var local = root.barDragSettleLocal
        if (local) {
          var centre = root.windowScreenPoint(item.mapToItem(null, local.x, local.y), window)
          return DragModel.settleFrame(from, { x: centre.x - root.barDragImageWidth / 2,
            y: centre.y - root.barDragImageHeight / 2 }, progress, root.barDragSettleFade)
        }
        var topLeft = root.windowScreenPoint(item.mapToItem(null, 0, 0), window)
        var bottomRight = root.windowScreenPoint(item.mapToItem(null, item.width, item.height), window)
        to = { x: (topLeft.x + bottomRight.x - root.barDragImageWidth) / 2,
          y: (topLeft.y + bottomRight.y - root.barDragImageHeight) / 2 }
      } catch (e) {
        to = null
      }
    }
    return DragModel.settleFrame(from, to, progress, root.barDragSettleFade)
  }

  function slotSettleHidden(slot) {
    return root.barDragSettling && !root.barDragSource && slot.instanceKey === root.barDragSettleKey
      && root.sameWindow(root.targetWindow(slot), root.barDragSettleWindow)
  }

  property var popupPlacements: []

  function placeWidgetPopups(owner) {
    // KeyboardPanel measures its distance from the bar's thickness
    // (barThickness, our barSizeFor(screen name), no edge gaps); an older
    // Omarchy measured from the whole layer surface, which includes our
    // transparent drawer/shadow space. Either way, compensate its gap to
    // open at the bar's edge (its window's extent), as Omarchy's bar does. A panel from a
    // drawer member opens there too: the drawer steps aside for it
    // (ManagedDrawer.steppedAside). PopupCard uses item anchors and must keep
    // its existing positioning.
    var seen = []
    function visit(item) {
      if (!item || seen.indexOf(item) !== -1) return
      seen.push(item)
      if ("cardOrigin" in item && "barH" in item && "anchorWindow" in item && "gap" in item) {
        var window = item.anchorWindow
        if (window && "managedDrawer" in window) {
          var records = root.popupPlacements.filter(function(record) { return !!record.panel })
          if (!records.some(function(record) { return record.panel === item })) {
            var record = { panel: item, gapOffset: item.gap - Style.gapsOut }
            records.push(record)
            root.popupPlacements = records
            item.gap = Qt.binding(function() {
              var host = item.anchorWindow
              if (!host) return Style.gapsOut + record.gapOffset
              var from = "barThickness" in item ? item.barThickness : (root.vertical ? host.width : host.height)
              return Math.round(Style.gapsOut + record.gapOffset + root.metricsOf(host).extent - from)
            })
          }
        }
        return
      }
      if ("children" in item) for (var i = 0; i < item.children.length; i++) visit(item.children[i])
      if ("resources" in item) for (var j = 0; j < item.resources.length; j++) visit(item.resources[j])
    }
    visit(owner)
  }

  function requestPopout(owner) {
    placeWidgetPopups(owner)
    if (activePopout === owner) return
    if (activePopout) {
      if ("closeForPopoutSwitch" in activePopout) activePopout.closeForPopoutSwitch()
      else if ("close" in activePopout) activePopout.close()
    }
    activePopout = owner
  }

  function releasePopout(owner) {
    if (activePopout === owner) activePopout = null
  }

  // The host closes every panel (shell.hideAll).
  function closePopouts() {
    var open = activePopout ? [activePopout] : []
    moduleSlots.forEach(function(slot) {
      var item = slot && slot.activeItem
      if (item && item.opened === true && open.indexOf(item) < 0) open.push(item)
    })
    open.forEach(function(item) {
      try {
        if (typeof item.close === "function") item.close()
      } catch (e) { console.warn("powerbar: a panel's close() threw:", e) }
    })
  }

  // Where the open panel's card stands and in which zone, so a panel taking
  // over in the same zone starts its card there and morphs it into its own
  // place (Omarchy's KeyboardPanel asks popoutCardFor as it opens, and
  // reports its card through notePopoutCard while open). Only a screen name
  // and four numbers are kept, whoever reports them; the zone comes from the
  // bar's own slots. A panel taking over in another zone opens fresh.
  property var popoutCard: null
  function popoutZoneOf(owner) {
    var slot = owner ? moduleSlots.find(function(s) { return s && s.activeItem === owner }) : null
    return slot ? String(slot.region || "") : ""
  }
  function notePopoutCard(card) {
    popoutCard = card ? { screen: String(card.screen || ""), zone: popoutZoneOf(activePopout),
                          x: Number(card.x) || 0, y: Number(card.y) || 0,
                          width: Number(card.width) || 0, height: Number(card.height) || 0 } : null
  }
  function popoutCardFor(owner) {
    var card = popoutCard
    if (!card || !card.zone || card.zone !== popoutZoneOf(owner)) return null
    return { screen: card.screen, x: card.x, y: card.y, width: card.width, height: card.height }
  }

  readonly property var surfaceEffects: {
    var effects = AppearanceModel.effects(appearanceConfig, Commons.Color.bar.background.a)
    // The notch is opaque and unblurred; its shadow is the user's.
    return notchMode ? Object.assign({}, effects, { blur: false, backgroundOpacity: 1 }) : effects
  }
  // Drawers always lie over windows, and so does a bar that autohides; those
  // surfaces keep a readable minimum opacity (AppearanceModel.overlayOpacity).
  readonly property color overlaySurfaceColor: Qt.alpha(inkFlipped ? themeForeground : background, AppearanceModel.overlayOpacity(surfaceEffects))
  readonly property color mainSurfaceColor: notchMode ? "black" : surfaceColorFor(surfaceEffects)
  function surfaceColorFor(effects) {
    return Qt.alpha(background, AppearanceModel.barOpacity(effects, autoHide, transparent, glassy))
  }

  // The notch's zones are islands that grow out of the camera, on every
  // screen (Preferences hides Style there).
  readonly property string barStyle: notchStyle ? "islands" : barOptions.style
  readonly property bool islands: barStyle === "islands"
  readonly property bool floating: barStyle === "floating"
  readonly property bool flat: barStyle === "flat"
  // Floating bars and islands keep this distance from the screen edges.
  readonly property real edgeGap: Style.space(4)
  // Counts highlight lightings, so overlapping highlights know which is newer.
  property real highlightClock: 0
  // How long a narrower value keeps its cell's width.
  readonly property int widthHoldMs: 8000
  readonly property bool autoHide: barOptions.autoHide
  // Whether widget activity slides an autohidden bar out (on by default).
  readonly property bool autoHideActivity: barOptions.autoHideActivity
  // The large bar is as thick as Preferences' Layout page draws it: the theme's
  // bar size plus a lip above and below each widget. Widgets keep their own
  // size and gain room around them; the islands' ends open up to match.
  // The notch has no small bar: its zones are as tall as the camera.
  readonly property bool largeBar: barOptions.largeBar || notchMode
  readonly property real largeBarLip: Style.space(6)
  function barSizeFor(vertical, large) {
    // Omarchy asks by screen name (notifications clear the bar by it).
    if (typeof vertical === "string") return screenBarSizes[vertical] || barSize
    var big = large === undefined ? largeBar : large
    // On the notch, the large bar is exactly as tall as the camera.
    if (big && !vertical && notchMode && screenNotch) return screenNotch.height
    return (vertical ? Style.bar.sizeVertical : Style.bar.sizeHorizontal) + (big ? largeBarLip * 2 : 0)
  }
  // Each screen's bar thickness by screen name, as Omarchy's bar reports it
  // to plugins (barSizes): barSize, or the notch's height where a top bar
  // has to reach past a camera notch, exactly that for a large flat bar.
  readonly property var screenBarSizes: {
    var sizes = ({})
    var screens = Quickshell.screens
    for (var i = 0; i < screens.length; i++) {
      var notch = notchFor(screens[i])
      sizes[screens[i].name] = fitsNotch(notch) ? notch.height
        : wrapsNotch(notch) ? NotchModel.floatingThickness(notch, barSize, edgeGap, vertical) : Math.max(barSize, notch ? notch.height : 0)
    }
    return sizes
  }
  // What a floating bar would be on this screen whatever the style now (its
  // size as the large bar option makes it, round the camera on a notched
  // top edge): Preferences keep their page that far and two gaps off the
  // bar's edge, so the page's top never moves with the style (PREFS-102).
  // Each screen's bar window thickness now, by screen name, gaps included:
  // Preferences keep their page clear of a bar thicker than the floating one
  // (the Notch style's on a screen without a camera).
  property var screenExtents: ({})
  function noteExtent(name, extent) {
    if (!name || screenExtents[name] === extent) return
    var next = Object.assign({}, screenExtents)
    next[name] = extent
    screenExtents = next
  }
  function floatingThicknessFor(screen) {
    var size = (vertical ? Style.bar.sizeVertical : Style.bar.sizeHorizontal) + (barOptions.largeBar ? largeBarLip * 2 : 0)
    return NotchModel.floatingThickness(notchFor(screen), size, edgeGap, vertical)
  }
  // A flat top bar on a notched screen is exactly as tall as the camera, large
  // or small (layout-zones.md ZONE-90); other screens keep the bar's size.
  function fitsNotch(notch) { return !!notch && !vertical && flat && !notchMode }
  // A floating bar there dips round the camera, a gap off it, and grows only
  // to keep a band one gap thick under it (appearance.md LOOK-147). The
  // Islands style takes that thickness for its island round the camera
  // (LOOK-155), on every island, whether or not that one shows.
  function wrapsNotch(notch) { return !!notch && !vertical && (floating || islands) && !notchMode }
  // A bar window's sizes (CellModel.metrics): its own thickness and cells
  // where a notch changes them (notchFit, notchWrap), else the bar's, which
  // also stand in before a window is known.
  readonly property var metricsLook: ({ flat: flat, edgeGap: edgeGap, flatMargin: Style.space(8),
    iconSlot: Style.bar.iconSlot, spacing: widgetSpacing, rounding: islandRounding })
  readonly property var metrics: CellModel.metrics(cellTokens, metricsLook, barSize, barExtent)
  function metricsOf(window) { return window && window.metrics ? window.metrics : metrics }

  // Camera notches (NotchModel.js, docs/behavior/layout-zones.md "Notch"):
  // the panels Omarchy's platform package describes, read as the shell starts
  // so a bar knows before it maps whether its screen may have one.
  // POWERBAR_DISPLAY_CUTOUTS points at another file (tests in a box).
  readonly property var displayCutouts: {
    // text() runs a failed load, which writes `missing`: read it first, or
    // this binding would be writing what it already depends on.
    var text = displayCutoutsFile.text();
    return displayCutoutsFile.missing ? [] : NotchModel.parseCutouts(text);
  }
  FileView {
    id: displayCutoutsFile
    // A file that went away describes nothing, whatever text() still holds.
    property bool missing: false
    path: Quickshell.env("POWERBAR_DISPLAY_CUTOUTS") || "/usr/share/omarchy-platform/display-cutouts.json"
    blockLoading: true
    watchChanges: true
    printErrors: false
    onLoaded: missing = false
    onLoadFailed: missing = true
    onFileChanged: reload()
  }
  // Each panel's camera width, which Omarchy's file lacks (notch-panels.json).
  readonly property var notchPanels: NotchModel.parsePanels(notchPanelsFile.text())
  FileView {
    id: notchPanelsFile
    path: root.pluginDir + "/notch-panels.json"
    blockLoading: true
    printErrors: false
  }
  // The physical mode Hyprland reports for a screen; Qt's whole-number
  // devicePixelRatio can't rebuild it at a fractional scale.
  function panelModeFor(screen) {
    var monitor = screen ? Hyprland.monitorFor(screen) : null
    return monitor ? ({ width: monitor.width, height: monitor.height,
      transform: monitor.lastIpcObject ? monitor.lastIpcObject.transform : 0 }) : null
  }
  // The notch a top bar meets on this screen ({ width, height } logical px),
  // or null. Omarchy's [bar] notch-height calibrates the height; read by name
  // since an Omarchy from before notches has no such token. edge: the bar's
  // edge to ask about (default: where it is).
  function notchFor(screen, edge) {
    if (!screen) return null
    return NotchModel.notchOf(displayCutouts, edge || position, screen.name, screen.width, screen.height, screen.devicePixelRatio,
      panelModeFor(screen), barOptions.notchWidth, Style.bar["notchHeight"], notchPanels, barOptions.notchHeight)
  }
  // The notch on the first screen that has one, for Preferences (null: none).
  // Asked for a top bar wherever the bar is: the Notch mode moves it there,
  // so a bar on another edge still offers it.
  readonly property var screenNotch: {
    var screens = Quickshell.screens
    for (var i = 0; i < screens.length; i++) {
      var notch = notchFor(screens[i], "top")
      if (notch) return notch
    }
    return null
  }
  // One cell, one inset (docs/behavior/layout-zones.md): every item gets a cell along the
  // bar, square for glyphs, and the cell is its highlight. Equal slots puts
  // cells one gutter apart; Equal gaps puts the same air between glyphs.
  readonly property string spacingMode: barOptions.spacingMode
  readonly property var cellTokens: CellModel.tokens({ bar: barSize, spacing: widgetSpacing, mode: spacingMode })
  // A bar fitted to a notch has the large bar's cells, as thick as the notch
  // leaves room for, whether or not the bar is large: the strip is the
  // camera's height either way, so the setting changes nothing there.
  function notchTokensFor(notch) {
    var large = CellModel.tokens({ bar: barSizeFor(false, true), spacing: widgetSpacing, mode: spacingMode })
    return Object.assign({}, large, { thickness: Math.max(0, Math.min(large.thickness, notch.height - 2 * large.inset)) })
  }
  // A group drawn as a menu has one size on every bar: rows, padding and icon
  // cells as the large bar's (groups.md GROUP-96). The live drawer and
  // Preferences' drawing of it both read these.
  // Drawers (strips and menus) have one size on every bar, the large bar's
  // own (never the notch's), and the bar's spacing.
  function drawerTokensFor(vertical) {
    return CellModel.tokens({ bar: (vertical ? Style.bar.sizeVertical : Style.bar.sizeHorizontal) + largeBarLip * 2, spacing: widgetSpacing, mode: spacingMode })
  }
  readonly property var drawerTokens: drawerTokensFor(vertical)
  // Compounds (several click targets in one widget) show a faint track over
  // the whole cell and a thumb over the hovered target.
  readonly property color highlightTrackColor: Qt.rgba(barForeground.r, barForeground.g, barForeground.b, 0.06)
  // The preferences button's glyph: nine dots, three by three.
  readonly property real preferencesGlyphSize: Style.space(2) * 3 + Style.spaceReal(2.5) * 2
  // Folded widget counts per screen, for Preferences' note: { screen: { left, center, right } }.
  property var zoneFitReports: ({})
  function reportZoneFit(screenName, folded) {
    var next = Object.assign({}, zoneFitReports)
    var counts = folded ? { left: folded.left.length, center: folded.center.length, right: folded.right.length } : null
    if (counts && counts.left + counts.center + counts.right > 0) next[screenName] = counts
    else delete next[screenName]
    if (!RenderModel.equal(next, zoneFitReports)) zoneFitReports = next
  }
  // The kit button that paints a widget's glyph, if any (depth-limited): an
  // icon button, or a text button showing a glyph (placeholders, group icons).
  // Only when that button is the widget's whole content: the search follows a
  // single painted child at each level (backgrounds aside), so compounds such
  // as Workspaces keep their measured span.
  function findKitGlyph(item, depth) {
    if (!item || depth > 3 || !item.visible) return null
    if ("glyphPaintedWidth" in item && "glyphFontSize" in item) return item
    if ("labelWidth" in item && "fontSize" in item && "text" in item && String(item.text) !== "") return item
    var kids = HighlightModel.withoutBadges(HighlightModel.paintedChildren(item)
      .filter(function(c) { return !HighlightModel.isBackground(c, item, false) }))
    return kids.length === 1 ? findKitGlyph(kids[0], depth + 1) : null
  }
  // A drawn icon that fills the kit's sizeless Loader gets the canvas the kit
  // meant for it (HighlightModel.unsizedIconLoaders, INTEG-156).
  function sizeDrawnIcons(item) {
    HighlightModel.unsizedIconLoaders(item).forEach(function(found) {
      var content = found.content
      found.loader.width = Qt.binding(function() { return content.sourceSize })
      found.loader.height = Qt.binding(function() { return content.sourceSize })
    })
  }
  // The Text item inside a kit button that paints `text`.
  function findGlyphText(item, text, depth) {
    if (!item || depth > 4) return null
    if ("font" in item && "baselineOffset" in item && "contentWidth" in item && String(item.text) === text && item.visible) return item
    var kids = item.children || []
    for (var n = 0; n < kids.length; n++) {
      var found = findGlyphText(kids[n], text, depth + 1)
      if (found) return found
    }
    return null
  }
  // The spill of the first (or last) visible slot in a Row or Column.
  function edgeSpill(container, last) {
    var kids = container ? container.children : []
    for (var n = 0; n < kids.length; n++) {
      var c = kids[last ? kids.length - 1 - n : n]
      if (c && c.cellSpill !== undefined && c.visible && !c.fitYielded && alongSize(c) > 0) return c.cellSpill
    }
    return 0
  }
  readonly property bool vertical: position === "left" || position === "right"
  // A point's or item's place and an item's length along the bar. Each reads
  // only what it returns, so a binding calling one depends on what the
  // ternary it replaces did.
  function along(p) { return vertical ? p.y : p.x }
  function alongSize(r) { return vertical ? r.height : r.width }
  readonly property int barSize: barSizeFor(vertical)
  // Widgets are drawn at this size whether or not the bar is large, so lists
  // of widget icons outside the bar keep to it.
  // Item highlight shared by the bar, its drawers and Preferences' layout
  // tiles: a fill in the bar's own foreground, nested inside island corners.
  readonly property color highlightHoverColor: Style.hoverFillFor(barForeground, Commons.Color.accent)
  readonly property color highlightSelectedColor: Style.selectedFillFor(barForeground, Commons.Color.accent)
  // On the bar itself the highlight deepens as the surface clears
  // (AppearanceModel.highlightAlpha); drawers and Preferences keep their own.
  function deepened(c, clear) { return Qt.alpha(c, AppearanceModel.highlightAlpha(c.a, mainSurfaceColor.a, clear)) }
  readonly property color onBarHoverColor: deepened(highlightHoverColor)
  readonly property color onBarSelectedColor: deepened(highlightSelectedColor)
  readonly property color onBarTrackColor: deepened(highlightTrackColor, 0.12)
  // The highlight for a slot: its cell, centred on the slot along the bar, at
  // the cell thickness across it, in `host` coordinates.
  // The cell centres on the item's own stretch: past `lead` and at most `span`
  // long, so a drop gap the slot holds before or after its widget is left out.
  function cellHighlight(item, host, strip, cell, lead, span) {
    var window = targetWindow(strip)
    var m = metricsOf(window), thickness = m.thickness, radius = m.highlightRadius
    var origin = item.mapToItem(host, 0, 0)
    var along = alongSize(item)
    var from = lead > 0 ? lead : 0
    var own = span > 0 ? Math.min(along - from, span) : along - from
    var s = strip.mapToItem(host, 0, 0)
    var start = root.along(origin) + from + (own - cell) / 2
    var cross = vertical ? s.x + (strip.width - thickness) / 2 : s.y + (strip.height - thickness) / 2
    // A widget in the notch's second row lights there.
    if (!vertical && item.wrapY > 0) cross += item.wrapY
    return vertical ? { x: cross, y: start, width: thickness, height: cell, radius: radius }
      : { x: start, y: cross, width: cell, height: thickness, radius: radius }
  }
  // A notch zone's second row (NotchModel.wrapRow), or null: list is the
  // zone's ModuleList, trail an item that ends it (the Preferences button).
  function zoneWrap(list, trail, side, length) {
    if (!list || !list.slotRow) return null
    var kids = list.slotRow.children, base = list.x + list.slotRow.x, spans = [], items = []
    for (var i = 0; i < kids.length; i++) {
      var k = kids[i]
      if (!k || k.cellSpill === undefined || !k.visible || !(k.width > 0)) continue
      spans.push({ start: base + k.x, end: base + k.x + k.width })
      items.push(k)
    }
    if (!items.length) return null
    var edge = side === "left" ? metrics.screenInset + metrics.endPad(items[0].cellSpill)
      : length - metrics.screenInset - metrics.endPad(items[items.length - 1].cellSpill)
    // The trail (the Preferences button) never wraps: it keeps its corner at
    // the screen edge, and the first row stops where it begins.
    var align = edge
    if (trail && trail.visible && trail.width > 0) edge = pinnedTrailX(trail, length)
    var w = NotchModel.wrapRow(spans, edge, side, align)
    if (!w) return null
    w.items = items.slice(w.from, w.to)
    w.spans = spans.slice(w.from, w.to)
    w.spill = { first: items[w.from].cellSpill, last: items[w.to - 1].cellSpill }
    return w
  }
  // Where the Preferences button sits at the screen edge on a top bar.
  function pinnedTrailX(trail, length) { return length - metrics.screenInset - metrics.endPad(trail.cellSpill) - trail.width }
  // Hang a zone's widgets as its wrap says, and bring the rest back.
  function applyWrap(list, trail, wrap, hanger, side, length) {
    var all = list && list.slotRow ? Array.prototype.slice.call(list.slotRow.children) : []
    if (trail) all.push(trail)
    all.forEach(function(k) {
      if (!k || k.wrapped === undefined) return
      var at = wrap ? wrap.items.indexOf(k) : -1
      if (at >= 0) {
        var span = wrap.spans[at]
        k.wrapShift = wrap.shift
        k.wrapHanger = hanger
        k.wrapAt = side === "left" ? span.end + wrap.shift - metrics.screenInset : length - metrics.screenInset - (span.start + wrap.shift)
      }
      k.wrapped = at >= 0
    })
  }
  function highlightInset(extent) { return Math.min(Style.space(3), Math.max(0, (extent - Style.space(16)) / 2)) }
  readonly property int barExtent: Math.ceil(barSize + (flat ? 0 : edgeGap * 2))
  readonly property real widgetSpacing: Style.space(AppearanceModel.clampTo(AppearanceModel.ranges.spacing, barConfig.powerbarSpacing))
  readonly property var themeIslandBorder: {
    var spec = themeCardBorder
    return spec.image && !AppearanceModel.frameFits(mainSurfaceColor, Commons.Color.popups.background) ? plainBorder(spec) : spec
  }
  // A line in the colour of a theme's picture frame (AppearanceModel.frameFits).
  function plainBorder(spec) { return Border.flat(spec.color, 1) }
  // The notch mode's zones take the camera's corners (notchCorners), not the
  // rounding setting.
  readonly property real islandRounding: notchMode ? Math.min(notchCorners.radius, barSize / 2) : roundingFor(appearanceConfig)
  readonly property var notchCorners: NotchModel.zoneCorners(screenNotch)
  // Every config delivery builds the spec afresh; an equal one keeps the last
  // object, so the islands, drawers, tooltip and strip that read it (through
  // Border.*) are not re-resolved for a change elsewhere in the config.
  readonly property var borderKept: ({})
  readonly property var islandBorder: {
    var next = borderFor(appearanceConfig)
    if (RenderModel.equal(borderKept.last, next)) return borderKept.last
    borderKept.last = next
    return next
  }
  // Surface geometry for a bar config.
  // Rounding stops at a full pill: past half the bar's thickness corners look
  // the same, and nested highlights would round past their cells.
  function roundingFor(config) {
    var v = config && config.powerbarIslandRounding
    var r = typeof v === "number" ? Style.space(AppearanceModel.clampTo(AppearanceModel.ranges.rounding, v)) : Style.cornerRadius
    return Math.min(r, barSize / 2)
  }
  function borderFor(config) {
    var c = config || {}
    if (c.powerbarIslandBorders === false) return Border.none()
    var custom = typeof c.powerbarIslandBorderWidth === "number"
    // A picture frame has one width, its own.
    var spec = JSON.parse(JSON.stringify(custom && themeIslandBorder.image ? plainBorder(themeIslandBorder) : themeIslandBorder))
    for (var side in spec.widths) {
      spec.widths[side] = (custom ? Style.spaceReal(AppearanceModel.clampTo(AppearanceModel.ranges.borderWidth, c.powerbarIslandBorderWidth)) : spec.widths[side])
    }
    return spec
  }
  // Rounding that reads as a full pill, in stored units (the slider's top).
  readonly property int roundingMax: AppearanceModel.roundingMax(barSize, Style.spacing.scale)

  function normalizePosition(value) {
    return BarModel.normalizePosition(value)
  }

  // Apply tray-pinning on top of the shared layout normalization so the
  // bar host and scriptable config helpers can't drift on entry shape.
  // The five zone lists; widgets of Omarchy's tray section are drawn on
  // demand right after the tray (powerbarList "tray": a drag takes them out).
  // Each list is normalized on its own, so an Omarchy that knows only three
  // sections keeps the center's other two.
  function normalizeLayout(layout) {
    var source = Util.isPlainObject(layout) ? layout : fallbackBarConfig.layout
    var shown = function(name) {
      return Util.normalizeLayout({ left: source[name] }).left.filter(function(entry) {
        return PreferencesModel.mode(entry) !== "hidden"
      })
    }
    var lists = {}
    for (var name of SectionsModel.lists) lists[name] = pinTrayToInner(shown(name), name)
    var tray = shown("tray").map(function(entry) {
      return Object.assign({ powerbarVisibility: "managed" }, entry, { powerbarList: "tray" })
    })
    if (tray.length) {
      var placed = SectionsModel.lists.some(function(name) {
        var at = lists[name].findIndex(function(entry) { return entryId(entry) === "omarchy.tray" })
        if (at >= 0) lists[name] = lists[name].slice(0, at + 1).concat(tray, lists[name].slice(at + 1))
        return at >= 0
      })
      if (!placed) lists.right = lists.right.concat(tray)
    }
    return GroupsModel.render(lists, GroupsModel.groups(barConfig))
  }

  // The tray drawer reveals inward (away from the bar edge). Place it at the
  // section's inner edge: start of the right section, end of the left/center
  // sections. The drawer's reserved space then sits next to the bar center,
  // not stranded mid-section.
  function pinTrayToInner(entries, section) {
    return BarModel.pinTrayToInner(entries, section)
  }

  function applyBarConfig() {
    var config = Util.isPlainObject(barConfig) ? barConfig : fallbackBarConfig

    updateGroups(config)
    position = normalizePosition(config.position)
    var look = AppearanceModel.barBackground(config)
    backgroundLook = look
    setRequestedTransparency(look === "none")
    if (look !== "none") glassy = look === "glassy"
    syncGlass()

    var next = normalizeLayout(config.layout)
    if (RenderModel.equal(layoutConfig, next)) return
    var structural = BarModel.inlineSettingsDelta(layoutConfig, next) === null
    if (structural) {
      if (!keepDrawerThroughEdit) closeManagedDrawer()
      barConfigSerial++
    }
    // A retained widget can update presentation synchronously during injection.
    // Treat structural-edit initialization as the baseline, as rebuilt owners
    // did, while ordinary settings and subsequent events retain their policy.
    reconcilingStructure = structural
    try { layoutConfig = next } finally { reconcilingStructure = false }
  }

  onBarConfigChanged: {
    // Older shapes are read into the five zone lists (SectionsModel): the read
    // copy comes back through here.
    retireZoneModes(barConfig)
    if (SectionsModel.needsRead(barConfig)) {
      barConfig = SectionsModel.read(JSON.parse(JSON.stringify(barConfig)))
      return
    }
    // Only when the last list says a theme went: then read it again first,
    // and the heal prunes from the new list.
    if (installedThemes.length && AppearanceModel.hasStaleThemes(barConfig, installedThemes.concat(themeName ? [themeName] : [])))
      themesLater.restart()
    // A config from the host is healed before it shows (healEdit), and while
    // edits wait to be written they show on top of it: the store shows it.
    if (configStore.delivered(barConfig)) return
    applyBarConfig()
    shownLayouts[configStore.layoutOwner] = JSON.parse(JSON.stringify(barConfig && barConfig.layout || {}))
  }
  // An owned Timer rather than a Qt.callLater closure: it stops with the bar
  // (Component.onDestruction), so no listing starts on a bar the host is
  // tearing down.
  Timer { id: themesLater; interval: 0; onTriggered: root.refreshThemes() }
  // A config from the retired zone modes is saved in the five lists once, after
  // the arrangements each mode kept are copied to the cache folder (never read
  // back): zone-layouts-<date>.json. They leave shell.json with that copy; a
  // copy that fails is tried again on the next start.
  property bool zoneModesRetired: false
  function retireZoneModes(bar) {
    if (zoneModesRetired || !Util.isPlainObject(bar) || !("powerbarZones" in bar || "powerbarZoneLayouts" in bar)) return
    zoneModesRetired = true
    var kept = SectionsModel.zoneLayouts(bar)
    zoneLayoutsBackup.command = ["sh", "-c", 'umask 077; mkdir -p -- "${1%/*}" || exit 1; [ -z "$2" ] || [ -e "$1" ] || printf "%s\\n" "$2" > "$1"',
      "sh", widgetImageDir.slice(0, widgetImageDir.lastIndexOf("/")) + "/zone-layouts-" + Qt.formatDate(new Date(), "yyyy-MM-dd") + ".json",
      kept ? JSON.stringify(kept, null, 2) : ""]
    zoneLayoutsBackup.running = true
  }
  Process {
    id: zoneLayoutsBackup
    onExited: function(code) {
      if (code === 0) root.heal({ zoneModesSaved: true })
      else console.warn("powerbar: could not copy the zone modes' arrangements to the cache folder; shell.json keeps them")
    }
  }
  // The layout last shown: where keys another writer dropped come back from
  // (HealModel; Omarchy's updateEntryInline keeps only a widget's id and
  // settings, INTEG-148).
  // Each by its owner (ConfigStore layoutOwner): keys never cross between them.
  readonly property var shownLayouts: ({})

  function layoutEntries(list) {
    var serial = barConfigSerial
    var entries = layoutConfig ? layoutConfig[list] : null
    return Array.isArray(entries) ? entries : []
  }
  // A zone's lists in bar order, and their entries as one run (ears: under
  // the Notch style's camera, RenderModel.zoneOf).
  function zoneLists(zone, ears) {
    return SectionsModel.lists.filter(function(list) { return RenderModel.zoneOf(list, ears, root.barOptions.centerSide) === zone })
  }
  function zoneEntries(zone, ears) {
    return [].concat.apply([], zoneLists(zone, ears).map(function(list) { return layoutEntries(list) }))
  }
  // The saved keys of a list in order, without group icons and the tray
  // section's widgets drawn in it.
  function savedKeys(list) {
    return layoutEntries(list).filter(function(entry) {
      return entry && !entry.powerbarGroupId && entry.powerbarInstance && entry.powerbarList !== "tray"
    }).map(function(entry) { return entry.powerbarInstance })
  }
  // The list a drop lands in: on a zone, the zone's own (the centre's box);
  // in a zone's drawer, its list (Right of center for the centre's); on dots,
  // the list they sit at the end of.
  function zoneDropList(zone) { return zone }
  function drawerList(zone) { return zone === "center" ? "centerEnd" : zone }
  function handleList(handle) {
    return handle.zone !== "center" ? handle.zone : handle.side === "start" ? "centerBegin" : "centerEnd"
  }

  // Tab order for the panels in one bar region. Scoped to a single bar surface
  // so tabbing walks the bar the open panel belongs to instead of hopping the
  // panel to another monitor's copy of the same widget.
  function panelNavigationSlots(region, window) {
    // One pass over the slots: the first open-able one per instance and per id.
    var byKey = Object.create(null), byId = Object.create(null)
    for (var j = 0; j < moduleSlots.length; j++) {
      var slot = moduleSlots[j]
      if (!slot || slot.region !== region) continue
      if (window && !sameWindow(slotWindow(slot), window)) continue
      var item = slot.activeItem
      if (!item || item.visible !== true || slot.visible !== true || slot.width <= 0 || slot.height <= 0) continue
      if (typeof item.open !== "function" || typeof item.close !== "function" || item.opened === undefined) continue
      if (slot.instanceKey && !byKey[slot.instanceKey]) byKey[slot.instanceKey] = slot
      if (slot.moduleName && !byId[slot.moduleName]) byId[slot.moduleName] = slot
    }
    var entries = zoneEntries(region, !!window && !!window.notchLook)
    var slots = []
    for (var i = 0; i < entries.length; i++) {
      // A widget on the bar twice is told apart by its instance.
      var key = entries[i] && typeof entries[i] === "object" ? entries[i].powerbarInstance : ""
      var found = key ? byKey[key] : byId[entryId(entries[i])]
      if (found) slots.push(found)
    }
    return slots
  }

  // The Nth panel in a bar region, counted the way the bar reads: layout order,
  // and only the panels actually on screen. A widget with no panel (the tray)
  // and one that is hiding itself are passed over, so the number lands on the
  // Nth panel icon the user can see rather than the Nth layout entry.
  // One-based, because it exists for hotkeys; anything else lands on no slot.
  //
  // Counted on the focused monitor's bar: under the Notch style a notched
  // screen's zones hold other widgets than the same zones elsewhere.
  // The host turns the answer into a summon by id; panelPick tells that
  // summon which copy was meant when the widget is on the bar twice.
  property var panelPick: null
  function panelWidgetIdAt(region, index) {
    var slots = panelNavigationSlots(String(region || ""), focusedBarWindow())
    var slot = slots[Math.round(Number(index)) - 1]
    if (!slot) return ""
    panelPick = { id: String(slot.moduleName || ""), instance: slot.instanceKey, at: Date.now() }
    return String(slot.moduleName || "")
  }

  function switchPanelFrom(owner, direction) {
    if (!owner) return false

    var currentSlot = null
    for (var i = 0; i < moduleSlots.length; i++) {
      var slot = moduleSlots[i]
      if (slot && slot.activeItem === owner) {
        currentSlot = slot
        break
      }
    }
    if (!currentSlot) return false

    var slots = panelNavigationSlots(currentSlot.region, slotWindow(currentSlot))
    if (slots.length < 2) return false

    var currentIndex = -1
    for (var j = 0; j < slots.length; j++) {
      if (slots[j] === currentSlot) {
        currentIndex = j
        break
      }
    }
    if (currentIndex < 0) return false

    var step = direction < 0 ? -1 : 1
    var nextSlot = slots[(currentIndex + step + slots.length) % slots.length]
    if (!nextSlot || !nextSlot.activeItem || nextSlot.activeItem === owner) return false

    nextSlot.activeItem.open()
    return true
  }

  // Every live instance of a widget id. A bar surface is built per monitor, so
  // a widget that appears once in the layout is still live once per screen.
  function moduleWidgets(pluginId) {
    var id = String(pluginId || "")
    var items = []
    if (!id) return items
    for (var i = 0; i < moduleSlots.length; i++) {
      var slot = moduleSlots[i]
      if (!slot || !slot.activeItem || slot.moduleName !== id) continue
      items.push(slot.activeItem)
    }
    return items
  }

  // The bar window on the monitor Hyprland has focused.
  function focusedBarWindow() {
    var windows = [], names = []
    for (var i = 0; i < moduleSlots.length; i++) {
      var w = targetWindow(moduleSlots[i])
      if (!w || !w.screen || windows.indexOf(w) >= 0) continue
      windows.push(w); names.push(String(w.screen.name || ""))
    }
    var at = KeysModel.startScreen(names, focusedScreenName())
    return at >= 0 ? windows[at] : null
  }
  // What a slot is called: a group's label, a widget's name.
  function slotName(slot) {
    if (!slot) return ""
    if (slot.groupHeader) return slot.groupConfig ? slot.groupConfig.label : ""
    return slot.displayName
  }
  // A widget's or group's shortcut as keycaps text ("Super Ctrl A"), or "".
  // The same as a list of keycaps (["Super", "Ctrl", "A"]), or [].
  function shortcutCaps(target) {
    var store = preferencesPane.shortcuts
    if (!store || !store.ready) return []
    var info = store.info(target)
    var keys = info && info.keys ? info.keys : info && info.positional ? info.positional : ""
    return keys ? ShortcutModel.caps(keys) : []
  }
  function refreshShortcuts() { if (preferencesPane.shortcuts) preferencesPane.shortcuts.refresh() }
  readonly property var shortcutStore: preferencesPane.shortcuts
  // The keyboard cursor's name card: the bar's tooltip, shown at once.
  function showCard(target, text) {
    if (!target || !text) { clearTooltip(); return }
    if (tooltipShown) { moveTooltip(target, text); return }
    clearTooltip()
    tooltipTarget = target
    tooltipText = text
    tooltipShown = true
  }
  function hideCard() { clearTooltip() }

  function slotScreenName(slot) {
    var window = slotWindow(slot)
    return window && window.screen ? String(window.screen.name || "") : ""
  }

  // The output Hyprland has focused, which is where a keyboard-summoned panel
  // belongs. Empty until Hyprland reports one, which leaves panel routing on
  // its per-monitor fallback rather than guessing at an output.
  function focusedScreenName() {
    var monitor = Hyprland.focusedMonitor
    return monitor ? String(monitor.name || "") : ""
  }

  // Resolve the live bar-widget instance for a plugin id (e.g. "omarchy.bluetooth").
  // Only widgets that expose popup open/close methods count; plain indicators
  // (clock, workspaces, tray) return null. Used by shell.summon/toggle so
  // panel hotkeys route through the bar instead of a per-target IPC handler
  // that only reaches whichever per-monitor instance claimed the target.
  function findPanelWidget(pluginId) {
    var id = String(pluginId || "")
    if (!id) return null
    var candidates = []
    for (var i = 0; i < moduleSlots.length; i++) {
      var slot = moduleSlots[i]
      if (!slot || !slot.activeItem) continue
      if (slot.moduleName !== id) continue
      var item = slot.activeItem
      if (typeof item.open !== "function" || typeof item.close !== "function" || item.opened === undefined) continue
      candidates.push({ slot: slot, instance: slot.instanceKey, screenName: slotScreenName(slot), opened: item.opened === true })
    }
    // Kept for a second, not used up: the host asks whether it is open, then
    // summons or hides it, and both must mean the same copy.
    var pick = panelPick && panelPick.id === id && Date.now() - panelPick.at < 1000 ? panelPick.instance : ""
    // One copy per monitor, plus a zero-size placeholder for anchored center
    // modules. See BarModel.pickPanelSlot for which one a hotkey acts on.
    var chosen = BarModel.pickPanelSlot(candidates, focusedScreenName(), pick)
    return chosen ? chosen.activeItem : null
  }

  function summonBarWidget(pluginId) {
    var item = findPanelWidget(pluginId)
    if (!item || typeof item.open !== "function") return false
    item.open()
    return true
  }

  // Whether summonBarWidget would open something worth seeing: a panel whose
  // hardware can be missing says so with panelAvailable.
  function canSummonBarWidget(pluginId) {
    var item = findPanelWidget(pluginId)
    return !!item && item.panelAvailable !== false
  }

  function hideBarWidget(pluginId) {
    var item = findPanelWidget(pluginId)
    if (!item || typeof item.close !== "function") return false
    item.close()
    return true
  }

  function isBarWidgetOpen(pluginId) {
    var item = findPanelWidget(pluginId)
    return !!item && item.opened === true
  }

  function entrySettings(entry) {
    return BarModel.entrySettings(entry)
  }

  function entryId(entry) {
    return BarModel.entryId(entry)
  }

  function entryIndex(entries, name) {
    return BarModel.entryIndex(entries, name)
  }

  function canonicalWidgetId(name) {
    return Util.canonicalWidgetId(name)
  }

  function customModuleType(entry) {
    return BarModel.customModuleType(entry)
  }

  function customModuleSource(entry) {
    var source = BarModel.customModulePath(entry, home, omarchyConfigDir)
    return source ? Util.fileUrl(source) : ""
  }

  Component.onCompleted: applyBarConfig()

  // Revealing the indicators widens the center island, which can slide a
  // neighbour under a stationary pointer or move the hovered icon away from it.
  // Collapsing on that un-hover would shift everything back and re-open the
  // peek, so once opened the reveal is held until the pointer leaves the bar.
  function setCenterSectionHovered(hovered) {
    centerHoverCount = Math.max(0, centerHoverCount + (hovered ? 1 : -1))
    if (hovered) {
      centerSectionRevealTimer.stop()
      // After the event: entering the centre on its dots asks for a side first.
      Qt.callLater(root.openCenterReveal)
    } else {
      centerSectionRevealTimer.restart()
    }
  }

  function openCenterReveal() {
    if (centerSectionHovered && centerRevealBlocks === 0) centerSectionRevealHeld = true
  }

  // The pointer on a zone's yield marker: end the hover moments it gave way to.
  function releaseYield(window, zone) {
    if (centerSectionRevealHeld && zone !== "center" && !centerSectionHovered) centerSectionRevealHeld = false
    if (window && window.inlineZone && window.inlineZoneName !== zone) window.inlineAsk("")
  }

  function setCenterHoverRevealSuppressed(value) {
    centerHoverRevealSuppressed = !!value
  }

  Timer {
    id: centerSectionRevealTimer
    interval: 120
    // Collapse only; opening is the center island's own hover, so a timer left
    // pending by a pointer that dipped off the bar cannot reveal anything.
    onTriggered: if (!KeysModel.revealHeld({ centerHovered: root.centerSectionHovered,
      barHovered: root.barHovered && !root.anyZoneHidden(), keysActive: root.barKeys.active,
      keysOnReveal: root.barKeys.onReveal })) root.centerSectionRevealHeld = false
  }

  // A zone hidden whole has no yield marker to release it (releaseYield), so
  // a reveal that hid one closes as the pointer leaves the centre.
  function anyZoneHidden() {
    return barPanels.instances.some(function(w) {
      return w.zoneHidden("left") || w.zoneHidden("center") || w.zoneHidden("right")
    })
  }

  function setBarHovered(hovered) {
    barHoverCount = Math.max(0, barHoverCount + (hovered ? 1 : -1))
    if (barHoverCount === 0) centerSectionRevealTimer.restart()
  }

  function run(command) {
    if (!command) return

    Util.execDetached(command)
  }

  // The older on/off form: clear or opaque.
  function toggleTransparency() {
    setBackground(root.requestedTransparent === true ? "opaque" : "none")
  }
  // Steps the background from clear to glassy to opaque and around, as
  // Omarchy's bar does (its menu and a double click on the bar).
  function cycleBackground() {
    setBackground(AppearanceModel.nextBackground(root.backgroundLook, root.omarchyGlassy))
  }
  // An Omarchy with glassy keeps `background` (and drops `transparent`, as
  // `omarchy bar background` does); an older one reads only `transparent`.
  function setBackground(look) {
    if (!root.canWriteConfig()) {
      root.setRequestedTransparency(look === "none")
      return
    }
    var glassyOmarchy = root.omarchyGlassy
    root.writeConfig(function(config) {
      if (!Util.isPlainObject(config.bar)) config.bar = {}
      if (glassyOmarchy) {
        config.bar.background = look
        delete config.bar.transparent
      } else {
        config.bar.transparent = look === "none"
        delete config.bar.background
      }
    })
  }

  function dropBarModule(source, toRegion, beforeKey, visibility) {
    if (!source || !source.savedList || !source.instanceKey || !toRegion) return false
    if (!root.canWriteConfig()) return false

    // Plain values: the edit runs again later, after the slot has moved.
    var region = source.savedList, key = source.instanceKey, grouped = !!source.memberGroup
    var changed = false
    root.writeConfig(function(config) {
      var layout = config.bar && config.bar.layout
      var from = layout && layout[region], to = layout && layout[toRegion]
      // A group icon is not a layout entry: it sits before its anchor entry, so
      // "before the group" means before that anchor (or the zone's end).
      var before = beforeKey
      if (before && GroupsModel.isGroupKey(before)) {
        var group = GroupsModel.groups(config.bar).find(function(g) { return GroupsModel.groupKey(g.id) === before })
        before = group && Array.isArray(to) && to.some(function(entry) { return entry && entry.powerbarInstance === group.before }) ? group.before : ""
      }
      changed = false
      if (!Array.isArray(from) || !Array.isArray(to) ||
          !from.some(function(entry) { return entry && entry.powerbarInstance === key }) ||
          (before && !to.some(function(entry) { return entry && entry.powerbarInstance === before }))) return
      // A group anchored on the moving widget stays where it is.
      var next = GroupsModel.nextAnchor(config, region, key)
      changed = BarModel.moveInstanceInConfig(config, region, key, toRegion, before, visibility)
      if (changed) GroupsModel.reanchor(config, region, key, next)
      if (grouped) changed = GroupsModel.assign(config, key, "") || changed
    })
    return changed
  }

  // After a group icon: the widget takes the group's place before its anchor,
  // and the group re-anchors on the widget so it stays in front of it.
  function dropAfterGroup(source, groupId, visibility) {
    if (!source || !root.canWriteConfig()) return false
    // Plain values: the edit runs again later, after the slot has moved.
    var region = source.savedList, key = source.instanceKey, grouped = !!source.memberGroup
    var changed = false
    root.writeConfig(function(config) {
      changed = false
      var group = GroupsModel.groups(config.bar).find(function(g) { return g.id === groupId })
      var to = group && config.bar.layout && config.bar.layout[group.section]
      if (!group || !Array.isArray(to)) return
      var anchor = to.some(function(entry) { return entry && entry.powerbarInstance === group.before }) ? group.before : ""
      var next = GroupsModel.nextAnchor(config, region, key)
      if (!BarModel.moveInstanceInConfig(config, region, key, group.section, anchor, visibility || "shown")
          && !(region === group.section)) return
      GroupsModel.reanchor(config, region, key, next)
      if (grouped) GroupsModel.assign(config, key, "")
      changed = GroupsModel.edit(config, groupId, { before: key }) || true
    })
    return changed
  }

  function passOwnGroup(source, groupId) {
    if (!source || !root.canWriteConfig()) return false
    var region = source.savedList, key = source.instanceKey
    var changed = false
    root.writeConfig(function(config) {
      changed = GroupsModel.passGroups(config, region, key, groupId)
    })
    return changed
  }

  function barZoneAt(point, window) {
    var coordinate = root.along(point)
    var length = root.alongSize(window)
    return SectionsModel.zones[Math.min(2, Math.max(0, Math.floor(coordinate * 3 / length)))]
  }

  // What a drag at scenePoint drops on. The measuring happens here (the
  // window, the open drawer, every slot's rect); the decisions are
  // DragModel.dropSurface and DragModel.resolveDrop, tested on their own.
  function moduleDropAtScene(scenePoint, sourceSlot) {
    var sourceWindow = root.slotWindow(sourceSlot) || root.barDragWindow
    var zone = "", inStrip = false, inDrawer = false, drawer = null, handle = null
    if (sourceWindow && sourceWindow.contentItem) {
      var content = sourceWindow.contentItem
      var barPoint = content.mapFromItem(null, scenePoint.x, scenePoint.y)
      drawer = sourceWindow.managedDrawer
      var surface = DragModel.dropSurface(barPoint, { width: content.width, height: content.height },
        { width: sourceWindow.width, height: sourceWindow.height }, root.position, root.metricsOf(sourceWindow).extent, root.barSize,
        drawer ? { open: drawer.opened, x: drawer.x, y: drawer.y, width: drawer.width, height: drawer.height } : null,
        !!(sourceSlot && sourceSlot.groupHeader && drawer && drawer.groupId))
      if (!surface) return null
      inStrip = surface.inStrip
      inDrawer = surface.inDrawer
      if (inStrip) zone = root.barZoneAt(barPoint, sourceWindow)
      handle = inStrip && typeof sourceWindow.foldHandleAt === "function" ? sourceWindow.foldHandleAt(barPoint) : null
      // A gap opening just before the dots pushes them along, and dropping on
      // them closes it again: the dots keep the drop while the pointer stays
      // where they were when they took it, so the two never trade places.
      var held = root.barDragHandleHeld
      if (inStrip && !handle && held && held.handle.shown && held.handle.visible && !held.handle.fitYielded
          && barPoint.x >= held.x1 && barPoint.x <= held.x2 && barPoint.y >= held.y1 && barPoint.y <= held.y2) handle = held.handle
    }

    // Landing follows the dragged widget's painted centre, not the pointer, so
    // a wide widget grabbed at one end lands where it looks.
    var probe = { x: scenePoint.x, y: scenePoint.y }
    // The ink is measured along the bar, so it only applies to a surface along
    // the bar: in a menu below a horizontal bar it pushed the landing a row on.
    var alongColumn = inDrawer ? drawer.stripVertical : root.vertical
    if (sourceSlot && sourceSlot.ink && sourceSlot.ink.length > 0 && alongColumn === root.vertical) {
      var inkCentre = (sourceSlot.ink.start + sourceSlot.ink.length / 2)
      if (alongColumn) probe.y = scenePoint.y - root.barDragOffsetY + inkCentre
      else probe.x = scenePoint.x - root.barDragOffsetX + inkCentre
    }
    var candidates = []
    var localSlots = sourceWindow && sourceWindow.moduleItems || []
    for (var i = 0; i < localSlots.length; i++) {
      var slot = localSlots[i]
      if (!slot || slot === sourceSlot || !slot.visible) continue
      // The drawer and main bar share an axis but are separate drop surfaces.
      // Never let a nearby drawer edge win over a group icon under the pointer.
      if (sourceWindow && (inStrip ? !!slot.drawerHost : !slot.drawerHost)) continue
      var item = slot.drawerHost || slot
      if (item.width <= 0 || item.height <= 0 || (!slot.mainVisible && !slot.drawerHost)) continue
      // Widgets in a zone an expansion hid keep their place but take no
      // drops: the pointer is over what is seen.
      if (!slot.drawerHost && slot.homeWindow && slot.homeWindow.zoneHidden(slot.region)) continue
      if (sourceWindow && !root.sameWindow(root.slotWindow(slot), sourceWindow)) continue

      var slotPoint = { x: slot.x, y: slot.y }
      try {
        slotPoint = item.mapToItem(null, 0, 0)
      } catch (e) {
      }

      candidates.push({
        slot: slot,
        region: slot.region,
        groupHeader: !!slot.groupHeader,
        inDrawer: !!slot.drawerHost,
        x: slotPoint.x,
        y: slotPoint.y,
        width: item.width,
        height: item.height,
        // A drawer row's side flips at its cell's centre, a bar slot's where
        // the gap would open under the dragged widget (DRAG-10).
        pivot: !slot.drawerHost ? root.barLandingPivot(slot, slotPoint, sourceSlot)
          : alongColumn ? slotPoint.y + slot.drawerHost.contentOffsetY + slot.drawerHost.baseHeight / 2
          : slotPoint.x + slot.drawerHost.contentOffsetX + slot.drawerHost.baseWidth / 2
      })
    }

    var shown = root.barDragDrop
    var drop = DragModel.resolveDrop({ candidates: candidates, probe: probe, point: scenePoint, sourceRect: root.barDragSourceRect,
      handle: !!handle, sourceInDrawer: !!(sourceSlot && sourceSlot.drawerHost), sourceGroupHeader: !!(sourceSlot && sourceSlot.groupHeader),
      alongColumn: alongColumn, previous: shown && shown.slot ? { slot: shown.slot, after: shown.after } : null,
      deadZone: root.dragDeadZone, inDrawer: inDrawer, zone: zone })
    // The dots: the widget joins the zone's on-demand widgets on their side.
    if (drop.handle) return { managedZone: handle.zone, managedList: root.handleList(handle), handle: true,
      handleToken: handle.inlineToken, managedBefore: root.handleDropBefore(handle, sourceSlot) }
    if (drop.drawer) return { drawer: drawer }
    return drop
  }

  // DragModel.landingPivot for a bar slot whose scene place is `at`. The room
  // open in its list is each slot's length past its rest (a drop gap, or the
  // dragged widget's own place, which the drop leaves) and the list's end gap.
  function barLandingPivot(slot, at, sourceSlot) {
    var list = slot.parent.parent
    var ahead = slot.cellLead, room = list.endGapLength, kids = slot.parent.children
    for (var i = 0; i < kids.length; i++) {
      var k = kids[i]
      if (!k || k.cellExtent === undefined) continue
      var rest = k === sourceSlot || k.fitFolded || k.claim === "" ? 0
        : k.cellExtent + (root.vertical ? k.settleExtraHeight : k.settleExtraWidth)
      var open = root.alongSize(k) - rest
      room += open
      if (k !== slot && root.along(k) < root.along(slot)) ahead += open
    }
    return DragModel.landingPivot(root.along(at) + slot.cellLead + slot.cellExtent / 2, ahead, room, list.startGrowth,
      root.vertical ? root.dragGapHeight : root.dragGapWidth)
  }

  // Dots at a zone's start take the widget at the start of the zone's list.
  function handleDropBefore(handle, sourceSlot) {
    if (handle.side !== "start") return ""
    var keys = savedKeys(handleList(handle))
    for (var i = 0; i < keys.length; i++) if (!sourceSlot || keys[i] !== sourceSlot.instanceKey) return keys[i]
    return ""
  }

  function visibleModuleSlot(list, key, sourceSlot, inDrawer) {
    var sourceWindow = root.slotWindow(sourceSlot) || root.barDragWindow
    for (var i = 0; i < moduleSlots.length; i++) {
      var slot = moduleSlots[i]
      if (!slot || slot === sourceSlot || slot.drawnList !== list || slot.instanceKey !== key ||
          slot.groupHeader || !!slot.drawerHost !== inDrawer || !slot.visible) continue
      var item = slot.drawerHost || slot
      if (item.width <= 0 || item.height <= 0 || (!slot.mainVisible && !slot.drawerHost)) continue
      if (sourceWindow && !root.sameWindow(root.slotWindow(slot), sourceWindow)) continue
      return slot
    }

    return null
  }

  function nextVisibleModuleKey(list, afterKey, sourceSlot, inDrawer) {
    var keys = savedKeys(list)
    var found = false
    for (var i = 0; i < keys.length; i++) {
      var key = keys[i]
      if (!found) {
        found = key === afterKey
        continue
      }

      if (visibleModuleSlot(list, key, sourceSlot, inDrawer)) return key
    }

    return ""
  }

  // Where a drop beside a widget on the bar lands in the saved layout. The bar
  // draws a zone's on-demand widgets as one run at its dots, so the drop is
  // read in drawn order: the widget lands at the gap (ZoneOrderModel).
  // The gap beside a bar widget, in the zone's drawn order (without the source).
  function barGap(targetSlot, after, sourceSlot) {
    var window = targetSlot.homeWindow
    if (!window) return null
    var sequence = []
    // A widget of the tray section is drawn here but saved elsewhere: it is
    // nobody's neighbour in the saved list.
    for (var model of window.zoneModels(targetSlot.region)) {
      for (var i = 0; i < model.count; i++) {
        var s = model.get(i)
        if (!s) continue
        sequence.push({ key: s.instanceKey, list: s.savedList, managed: s.managed, group: s.groupHeader,
          expanded: s.inlineShown && s.mainVisible, hidden: !s.mainVisible })
      }
    }
    var rest = sequence.filter(function(item) { return item.key !== sourceSlot.instanceKey })
    var at = rest.findIndex(function(item) { return item.key === targetSlot.instanceKey })
    if (at < 0) return null
    return { sequence: sequence, rest: rest, gap: at + (after ? 1 : 0), list: targetSlot.drawnList }
  }
  // A gap inside an expansion's run lands On demand; where the shown widgets
  // meet the expansion it joins the run of the widget the pointer is on
  // (ZoneOrderModel.landsOnDemand).
  function barGapOnDemand(targetSlot, after, sourceSlot) {
    var g = barGap(targetSlot, after, sourceSlot)
    return !!g && ZoneOrderModel.landsOnDemand(g.rest, g.gap, targetSlot.instanceKey, !!targetSlot.homeWindow.notchLook)
  }
  function barDropBefore(targetSlot, after, sourceSlot, managed) {
    var g = barGap(targetSlot, after, sourceSlot)
    if (!g) return ""
    return ZoneOrderModel.dropBefore({ sequence: g.sequence, gap: g.gap, list: g.list, managed: managed,
      layout: savedKeys(g.list), source: sourceSlot.instanceKey })
  }

  // A drag from the keyboard (keyboard.md KEYS-86): the edit moves the slots
  // in the layout at once, then each one that moved (on the bar or in the
  // open drawer) is drawn from where it was and glides to its new place, the
  // dragged one over the rest. edit() returns whether it changed anything.
  readonly property int keysGlideMs: 170
  function glideEdit(window, lead, edit) {
    if (!window || !animationsEnabled) return edit()
    var hostOf = function(s) {
      var host = s.drawerHost || s
      return host.visible && host.width > 0 && host.height > 0 && (s.drawerHost || s.mainVisible) ? host : null
    }
    var before = []
    ;(window.moduleItems || []).forEach(function(s) {
      var host = s ? hostOf(s) : null
      if (host) before.push({ slot: s, at: host.mapToItem(null, 0, 0) })
    })
    var changed = edit()
    if (!changed) return changed
    // Lay the rows out now, so each slot is measured where it goes.
    var laid = []
    ;(window.moduleItems || []).forEach(function(s) {
      var row = s && (s.drawerHost || s).parent
      if (row && laid.indexOf(row) < 0 && typeof row.forceLayout === "function") { laid.push(row); row.forceLayout() }
    })
    before.forEach(function(b) {
      var host = hostOf(b.slot)
      if (!host || typeof host.glideFrom !== "function") return
      var now = host.mapToItem(null, 0, 0)
      var dx = b.at.x - (now.x - host.shiftX), dy = b.at.y - (now.y - host.shiftY)
      if (Math.abs(dx) + Math.abs(dy) > 0.5) host.glideFrom(dx, dy, root.keysGlideMs, b.slot === lead)
    })
    return changed
  }

  function dropBarModuleAtTarget(sourceSlot, drop) {
    if (!sourceSlot || !drop) return false
    if (drop.source) return false
    // Into an open drawer (a zone's or a group's): it stays open under the
    // pointer, as the bar does, and leaves on the exit grace.
    var intoDrawer = !!drop.drawer || (!!drop.slot && !!drop.slot.drawerHost)
    if (intoDrawer && root.managedOwner) {
      root.managedOwner.entered = true
      root.keepDrawerThroughEdit = true
      try { return root.dropAt(sourceSlot, drop) } finally { root.keepDrawerThroughEdit = false }
    }
    return root.dropAt(sourceSlot, drop)
  }
  // Where the dragged widget or group icon lands, by the drop's target.
  function dropAt(sourceSlot, drop) {
    var targetSlot = drop.slot, afterTarget = drop.after
    if (sourceSlot.groupHeader) {
      var id = sourceSlot.entry.powerbarGroupId
      if (drop.managedZone) return root.editGroups(function(config) {
        GroupsModel.moveHeader(config, id, drop.managedList, drop.managedBefore || "", "", false, "managed")
      })
      if (drop.drawer) {
        if (drop.drawer.groupId) return false
        var drawerZone = root.drawerList(drop.drawer.zone)
        return root.editGroups(function(config) {
          GroupsModel.moveHeader(config, id, drawerZone, "", "", false, "managed")
        })
      }
      if (targetSlot && targetSlot.drawerHost && targetSlot.memberGroup) return false
      var headerMode = targetSlot && (targetSlot.drawerHost || root.barGapOnDemand(targetSlot, afterTarget, sourceSlot)) ? "managed" : "shown"
      var before = !targetSlot ? ""
        : !targetSlot.drawerHost ? root.barDropBefore(targetSlot, afterTarget, sourceSlot, headerMode === "managed")
        : !afterTarget ? targetSlot.instanceKey : nextVisibleModuleKey(targetSlot.drawnList, targetSlot.instanceKey, sourceSlot, true)
      var section = targetSlot ? targetSlot.drawnList : root.zoneDropList(drop.zone)
      var besideGroup = targetSlot && targetSlot.groupHeader ? targetSlot.entry.powerbarGroupId : ""
      return root.editGroups(function(config) {
        GroupsModel.moveHeader(config, id, section, before, besideGroup, afterTarget, headerMode)
      })
    }
    if (drop.managedZone) return root.dropBarModule(sourceSlot, drop.managedList, drop.managedBefore || "", "managed")
    if (drop.drawer) {
      if (drop.drawer.groupId) return root.assignGroup(sourceSlot.instanceKey, drop.drawer.groupId, "", true)
      return root.dropBarModule(sourceSlot, root.drawerList(drop.drawer.zone), "", "managed")
    }
    if (drop.zone) return root.dropBarModule(sourceSlot, root.zoneDropList(drop.zone), "", "shown")
    if (drop.into) return root.assignGroup(sourceSlot.instanceKey, targetSlot.entry.powerbarGroupId)
    // Before a group drawn just before the widget itself (anchored on it): the
    // widget passes the group, which re-anchors after it. As a move in the
    // layout it would be no move at all.
    if (targetSlot.groupHeader && !afterTarget && !targetSlot.drawerHost && targetSlot.drawnList === sourceSlot.savedList
        && !sourceSlot.memberGroup && !!targetSlot.managed === !!sourceSlot.managed && root.passOwnGroup(sourceSlot, targetSlot.entry.powerbarGroupId)) return true
    // Inside an inline expansion's run the widget joins it On demand; where the
    // shown widgets meet the expansion it lands shown.
    var visibility = targetSlot.drawerHost || root.barGapOnDemand(targetSlot, afterTarget, sourceSlot) ? "managed" : "shown"
    // Right after a group icon of the same run (dropped on it, or before the
    // widget that follows it): a group is not a layout entry, so the widget
    // takes the group's place and the group re-anchors in front of it.
    if (!targetSlot.drawerHost) {
      var g = root.barGap(targetSlot, afterTarget, sourceSlot)
      var near = g ? ZoneOrderModel.neighbours(g.rest, g.gap) : null
      var prev = near ? near.prev : null
      var header = prev && prev.group ? root.moduleSlots.find(function(x) { return x && x.instanceKey === prev.key }) : null
      if (header && !!prev.managed === (visibility === "managed") && (!near.next || near.next.list === prev.list))
        return root.dropAfterGroup(sourceSlot, header.entry.powerbarGroupId, visibility)
    }
    if (targetSlot.drawerHost && targetSlot.memberGroup) {
      var group = targetSlot.memberGroup
      var index = group.items.indexOf(targetSlot.instanceKey) + (afterTarget ? 1 : 0)
      return root.assignGroup(sourceSlot.instanceKey, group.id, group.items[index] || "", true)
    }
    var beforeKey = !targetSlot.drawerHost ? root.barDropBefore(targetSlot, afterTarget, sourceSlot, visibility === "managed")
      : afterTarget ? nextVisibleModuleKey(targetSlot.drawnList, targetSlot.instanceKey, sourceSlot, true) : targetSlot.instanceKey
    return dropBarModule(sourceSlot, targetSlot.drawnList, beforeKey, visibility)
  }

  function moduleTargetClickable(target) {
    return target
      && target.visible !== false
      && target.opacity !== 0
      && target.interactive !== false
      && target.pressable !== false
      && target.concealed !== true
      && typeof target.triggerPress === "function"
  }

  // Only the clicked widget's own targets (and targets not yet tied to a
  // widget) can take its click. A hidden widget's content keeps its size and
  // opacity inside a zero-width slot that positioners leave where it was, so a
  // scan of every target let invisible widgets steal clicks from visible ones.
  function moduleClickTargetAt(slot, localX, localY) {
    var own = slot.slotTargets
    for (var i = clickTargets.length - 1; i >= 0; i--) {
      var target = clickTargets[i]
      if (own.indexOf(target) < 0 && pendingTargets.indexOf(target) < 0) continue
      if (!moduleTargetClickable(target)) continue

      var targetPoint = { x: localX, y: localY }
      try {
        targetPoint = slot.mapToItem(target, localX, localY)
      } catch (e) {
        continue
      }

      if (targetPoint.x >= 0 && targetPoint.x <= target.width &&
          targetPoint.y >= 0 && targetPoint.y <= target.height) {
        return target
      }
    }

    if (moduleTargetClickable(slot.activeItem)) return slot.activeItem
    return null
  }

  function pressModuleClickTarget(slot, button, localX, localY) {
    var target = moduleClickTargetAt(slot, localX, localY)
    if (!target) return false

    if (root.managedOwner && !slot.drawerHost && !slot.groupHeader) {
      // Capture before closing: restoring managed widgets can move this slot.
      // Dispatch after the drawer has released its widgets and focus grab.
      root.closeManagedDrawer()
      Qt.callLater(function() {
        if (root.moduleTargetClickable(target)) target.triggerPress(button)
      })
    } else {
      target.triggerPress(button)
    }
    return true
  }

  function colorHex(colorValue) {
    var c = colorValue
    if (typeof c === "string") c = Qt.color(c)
    function hexChannel(value) {
      var s = Math.round(Util.clamp(value, 0, 1) * 255).toString(16)
      return s.length < 2 ? "0" + s : s
    }
    return "#" + hexChannel(c.r) + hexChannel(c.g) + hexChannel(c.b)
  }

  function setRequestedTransparency(value) {
    var nextTransparent = value === true
    requestedTransparent = nextTransparent
    if (!nextTransparent) {
      foregroundAnimationEnabled = false
      useTransparentForeground = false
      transparent = false
      transparentForeground = themeForeground
      restoreForegroundAnimation()
      return
    }
    scheduleTransparentForegroundRefresh()
  }

  function restoreForegroundAnimation() {
    Qt.callLater(function() {
      Qt.callLater(function() { root.foregroundAnimationEnabled = true })
    })
  }

  function scheduleTransparentForegroundRefresh() {
    if (!requestedTransparent) {
      transparentForeground = themeForeground
      return
    }
    transparentForegroundTimer.restart()
  }

  // A change that lands while omarchy-bar-text-color runs (a theme switch
  // during a move) is answered by one more run once it is done, not dropped.
  property bool transparentAgain: false
  function refreshTransparentForeground() {
    if (!requestedTransparent) return
    if (transparentForegroundProc.running) { transparentAgain = true; return }

    transparentForegroundProc.command = [
      "omarchy-bar-text-color",
      root.position,
      String(root.barSize),
      colorHex(root.themeForeground),
      colorHex(root.themeContrastForeground)
    ]
    transparentForegroundProc.running = true
  }

  onRequestedTransparentChanged: scheduleTransparentForegroundRefresh()
  onPositionChanged: { closeManagedDrawer(); scheduleTransparentForegroundRefresh() }
  onThemeForegroundChanged: { themeNameFile.reload(); themeLookFile.reload(); scheduleTransparentForegroundRefresh() }
  onThemeContrastForegroundChanged: { themeNameFile.reload(); themeLookFile.reload(); scheduleTransparentForegroundRefresh() }

  Timer {
    id: transparentForegroundTimer
    interval: 120
    repeat: false
    onTriggered: root.refreshTransparentForeground()
  }

  Process {
    id: transparentForegroundProc
    onExited: if (root.transparentAgain) { root.transparentAgain = false; root.scheduleTransparentForegroundRefresh() }
    stdout: SplitParser {
      onRead: function(line) {
        var value = String(line || "").trim()
        // "mist" (Omarchy since r9881): no one colour reads on this wallpaper.
        // Omarchy's bar puts a soft panel behind its text; Powerbar draws its
        // own surface, with the theme's text, until a wallpaper that reads.
        var mist = value === "mist"
        if (!mist && !/^#[0-9A-Fa-f]{6}$/.test(value)) return

        root.foregroundAnimationEnabled = false
        root.transparentForeground = mist ? root.themeForeground : value
        if (root.requestedTransparent) {
          root.useTransparentForeground = !mist
          root.transparent = !mist
          if (mist) root.glassy = false
        }
        root.restoreForegroundAnimation()
      }
    }
  }

  FileView {
    path: root.stateHome + "/omarchy/current"
    watchChanges: true
    printErrors: false
    // A theme applied again (an overlay changed) keeps its name and colours:
    // its powerbar.toml is read again here.
    onFileChanged: { root.scheduleTransparentForegroundRefresh(); themeLookFile.reload() }
  }

  function runProcess(process) {
    if (!process.running)
      process.running = true
  }

  // While the keyboard mode holds a bar, its card names the cursor, which
  // follows the pointer there: the pointer's tooltips on that bar neither
  // show nor take the card down.
  function keysCardHolds(target) { return barKeys.here && targetBelongsToWindow(target, barKeys.window) }
  function showTooltip(target, text) {
    if (keysCardHolds(target)) return

    // A widget yielded, hidden or folded off the bar is still hovered by Qt
    // (it hovers disabled items); it shows no tooltip.
    var owner = resolveTargetSlot(target)
    var unseen = !!owner && !owner.drawerHost && !owner.mainVisible
    // As on Omarchy's bar, a widget's tooltip is its own text, and a widget
    // that brings none shows none. Shortcuts live in the keyboard mode's ?
    // sheet and in Preferences, not in tooltips.
    if (unseen || !targetTooltipHovered(target) || !text) {
      clearTooltip()
      tooltipRequest += 1
      return
    }
    // One already up stays until this one takes its place (moveTooltip).
    var moving = tooltipShown
    if (!moving) clearTooltip()

    var request = tooltipRequest + 1
    tooltipRequest = request
    pendingTooltipTarget = target
    pendingTooltipText = text

    Qt.callLater(function() {
      if (request !== tooltipRequest) return
      if (!targetTooltipHovered(pendingTooltipTarget)) {
        clearTooltip()
        return
      }
      if (moving && tooltipShown) { moveTooltip(pendingTooltipTarget, pendingTooltipText); return }
      tooltipTarget = pendingTooltipTarget
      tooltipText = pendingTooltipText
      pendingTooltipTarget = null
      pendingTooltipText = ""
      tooltipTimer.interval = Date.now() < tooltipWarmUntil ? 1 : 400
      tooltipTimer.restart()
    })
  }

  function hideTooltip(target, now) {
    if (tooltipTarget !== target && pendingTooltipTarget !== target) return
    if (keysCardHolds(target) && tooltipTarget === barKeys.cardTarget) return
    // The pointer left the widget whose tooltip is up: it stays a moment, so
    // a pointer crossing to the next widget moves it there (moveTooltip).
    // A hide while the widget is still hovered (a press), or one the bar
    // asks for (`now`: a drag starting, dots giving way), is at once.
    if (now !== true && tooltipShown && tooltipTarget === target && !targetTooltipHovered(target)) {
      if (!tooltipLinger.running) tooltipLinger.start()
      return
    }

    tooltipRequest += 1
    clearTooltip()
  }

  Timer {
    id: tooltipLinger
    interval: 80
    onTriggered: if (!root.targetTooltipHovered(root.tooltipTarget)) { root.tooltipRequest += 1; root.clearTooltip() }
  }

  Timer {
    id: tooltipTimer
    interval: 400
    onTriggered: {
      if (root.targetTooltipHovered(root.tooltipTarget)) root.tooltipShown = true
      else root.clearTooltip()
    }
  }

  Timer {
    interval: 100
    running: root.tooltipShown
    repeat: true
    onTriggered: if (!root.targetTooltipHovered(root.tooltipTarget)) root.hideTooltip(root.tooltipTarget)
  }

  // Presence of the `bar-off` flag = bar hidden. Watching the parent toggles
  // directory because FileView can't observe a file that doesn't exist yet,
  // and the flag is created/removed by `omarchy-toggle-bar`.
  Process {
    id: barHiddenProbe
    running: true
    command: ["bash", "-c", "[[ -f $HOME/.local/state/omarchy/toggles/bar-off ]] && echo yes || echo no"]
    stdout: SplitParser { onRead: function(line) {
      var off = String(line).trim() === "yes"
      // Autohide: Omarchy's bar toggle (Super+Shift+Space) reveals the bar
      // instead of hiding it for good, and the flag goes back off.
      if (off && !root.barOffFlag && root.autoHide) root.revealFromToggle()
      else root.barOffFlag = off
    } }
  }

  // The bar toggle on an autohidden bar works like the pointer at the edge:
  // the bar slides out and stays while the toggle's key is held, and slides
  // away the usual delay after it is let go (a tap: at once). Omarchy's own
  // bind fires once, on the press, so the key is followed by asking Hyprland
  // whether it is still down (hl.is_key_down): the toggle bind's key, or any
  // modifier when the bind can't be found. Nothing new is bound.
  property bool toggleHeld: false
  function revealFromToggle() {
    toggleHeld = true
    toggleKeyWatch.running = false
    toggleKeyWatch.running = true
    run("omarchy-toggle bar-off off")
  }
  Process {
    id: toggleKeyWatch
    command: ["bash", "-c", `
      key=$(hyprctl binds -j 2>/dev/null | jq -r 'map(select(.description == "Toggle top bar"))[0].key // ""' 2>/dev/null)
      # A key name goes into Lua below: only a plain one (letters, digits, _).
      case "$key" in *[!A-Za-z0-9_]*) key="" ;; esac
      mods='down("Super_L") or down("Super_R") or down("Shift_L") or down("Shift_R") or down("Control_L") or down("Control_R") or down("Alt_L") or down("Alt_R")'
      if [ -n "$key" ]; then held="down(\\"$key\\") or down(string.lower(\\"$key\\"))"; else held=$mods; fi
      lua="local function down(k) local ok, r = pcall(hl.is_key_down, k); return ok and r == true end; return $held"
      # At most a minute, a poll every 50 ms, all through one REPL: it answers
      # each line it reads, so a long hold spawns no process per poll.
      coproc REPL { exec hyprctl repl 2>/dev/null; }
      for i in $(seq 1200); do
        echo "$lua" >&"\${REPL[1]}" 2>/dev/null || break
        answer=""
        while IFS= read -r -t 1 line <&"\${REPL[0]}"; do
          case "$line" in true|false) answer=$line; break ;; esac
        done
        [ "$answer" = true ] || break
        sleep 0.05
      done
      kill "$REPL_PID" 2>/dev/null
      echo released`]
    stdout: SplitParser { onRead: function(line) { if (String(line).trim() === "released") root.toggleHeld = false } }
    onExited: root.toggleHeld = false
  }
  FileView {
    path: root.home + "/.local/state/omarchy/toggles"
    watchChanges: true
    printErrors: false
    onFileChanged: barHiddenProbe.running = true
  }

  // The directory watch can permanently stop delivering events after flag
  // changes land in quick succession, stranding the bar off screen until the
  // shell restarts. `omarchy-toggle-bar` nudges this after flipping the flag
  // so the probe re-reads it even when the watch has gone quiet.
  IpcHandler {
    target: "omarchy.bar"

    // Start rather than restart: a probe already in flight was launched by the
    // directory watch after the flag flipped, so its answer is current, and
    // killing it here can swallow the result entirely.
    function syncHidden(): void {
      barHiddenProbe.running = true
    }
  }

  // Whether every screen's bar is mapped with a widget loaded in it, where the
  // layout has any: Omarchy's restart cover fades once it is.
  function drawn() {
    return barPanels.instances.every(function(w) { return w.backingWindowVisible })
      && (!placedWidgetIds.length || moduleSlots.some(function(slot) { return slot && slot.activeItem }))
  }

  Variants {
    id: barPanels
    model: Quickshell.screens

    delegate: Component {
      BarPanel {
        required property var modelData

        screen: modelData
      }
    }
  }

  Variants {
    model: Quickshell.screens

    delegate: Component {
      DragGhostPanel {
        required property var modelData

        screen: modelData
        ghostScreen: modelData
      }
    }
  }

  Variants {
    model: Quickshell.screens

    delegate: Component {
      BarMoveGhostPanel {
        required property var modelData

        screen: modelData
        ghostScreen: modelData
      }
    }
  }

  Component { id: emptyModuleComponent; Item { implicitWidth: 0; implicitHeight: 0; visible: false } }

}
