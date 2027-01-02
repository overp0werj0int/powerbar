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
import "ManagedModel.js" as ManagedModel
import "DragModel.js" as DragModel
import "CellModel.js" as CellModel
import "ZoneFitModel.js" as ZoneFitModel
import "NotchModel.js" as NotchModel
import "InlineQueue.js" as InlineQueue
import "RenderModel.js" as RenderModel
import "SectionsModel.js" as SectionsModel
import "ZoneOrderModel.js" as ZoneOrderModel
import "MotionModel.js" as MotionModel
import "BarKeysModel.js" as KeysModel
import "TooltipModel.js" as TooltipModel

PanelWindow {
  id: barWindow
  Component.onDestruction: {
    root.reportZoneFit(barWindow.screen ? barWindow.screen.name : "", null)
    if (centerInlineBusy) root.centerRevealBlocks = Math.max(0, root.centerRevealBlocks - 1)
    // A monitor going away takes its bar: the keyboard mode on it ends, or
    // it would stay active with no bar to hold the cursor (and keep a
    // switched-off bar shown, INTEG-43).
    if (barKeysItem.window === barWindow) barKeysItem.leave()
  }
  property alias managedDrawer: drawer
  property alias managedSubmenu: submenu
  // The bar's highlights slide from one to the next within a zone (LOOK-139).
  readonly property HighlightGlide highlightGlide: HighlightGlide {}
  // And so does a drag's landing outline (DRAG-75).
  readonly property HighlightGlide dropGlide: HighlightGlide {}
  // The frame log's timeline for this screen's bar (FrameLog.qml).
  readonly property string evScreen: screen ? screen.name : "?"
  Connections {
    target: barWindow
    enabled: root.frameLog
    function onInlineRequestChanged() { root.ev("ask", (barWindow.inlineRequest || "-") + " on " + barWindow.evScreen) }
    function onInlineZoneChanged() {
      root.ev("inline", (barWindow.inlineZone ? "open " + barWindow.inlineZone : "close") + " on " + barWindow.evScreen
        + (barWindow.inlineZone && barWindow.inlineGiveWay ? " giveway" : ""), MotionModel.inlineMs(barWindow.inlineZone !== "", barWindow.inlineGiveWay))
    }
    function onInlineHandleZoneChanged() { root.ev("dots", (barWindow.inlineHandleZone || "-") + " on " + barWindow.evScreen) }
    function onAutoHideShownChanged() { root.ev("strip", (barWindow.autoHideShown ? "out" : "away") + " on " + barWindow.evScreen, root.animationsEnabled ? MotionModel.stripMs(barWindow.autoHideShown, barWindow.notchLook) : 0) }
    function onPeekingChanged() { root.ev("peek", (barWindow.peeking ? Object.keys(barWindow.peekItems).join(",") : "end") + " on " + barWindow.evScreen) }
  }
  // The zone dots in this window, for drops (FoldHandle registers itself).
  property var foldHandles: []
  function registerFoldHandle(handle, present) {
    var list = foldHandles.filter(function(h) { return h !== handle })
    if (present) list.push(handle)
    foldHandles = list
  }
  function foldHandleAt(point) {
    for (var i = 0; i < foldHandles.length; i++) {
      var h = foldHandles[i]
      if (!h || !h.shown || h.fitYielded || !h.visible || zoneHidden(h.zone)) continue
      var a = h.mapToItem(barWindow.contentItem, 0, 0), b = h.mapToItem(barWindow.contentItem, h.width, h.height)
      if (point.x >= Math.min(a.x, b.x) && point.x <= Math.max(a.x, b.x) && point.y >= Math.min(a.y, b.y) && point.y <= Math.max(a.y, b.y)) return h
    }
    return null
  }
  property alias widgetStore: widgetStore
  property var widgetModels: ({ left: leftModel, centerBegin: centerBeginModel, center: centerModel,
    centerEnd: centerEndModel, right: rightModel })
  property var moduleItems: []
  // The zone fit for this window (docs/design/zone-fit.md): the one
  // place that decides which widgets fold into their zone's drawer, which
  // yield to a moment, and whether a zone is expanded inline. Its inputs are
  // bindings; refit() turns them into one result and publishes it at once.
  property var zoneFit: null
  property var zoneFitFolded: ({})
  property var zoneFitYielded: ({})
  property var zoneFitOwn: ({})
  // The last fit without a moment: moments freeze it.
  property var zoneFitLasting: null
  property string zoneFitLine: ""
  // A zone an inline expansion or a reveal hides whole, island and all, while
  // it lasts.
  function zoneHidden(zone) { return !!(zoneFit && zoneFit.hidden && zoneFit.hidden[zone]) }
  // Everything growing right now, highest priority first: a drag gap, the
  // indicators' hover reveal, activity reveals (one per zone), and last the
  // inline expansion, the one that can always give way to the drawer.
  readonly property var zoneFitMoments: {
    var out = []
    var preview = root.dragPreview
    if (preview.ready && preview.targetSurface.indexOf("bar:") === 0)
      out.push({ zone: preview.targetSurface.slice(4), sourceKey: preview.sourceKey })
    var items = moduleItems
    if (root.centerRevealMoment) {
      var indicators = items.find(function(s) {
        return s && s.region === "center" && root.canonicalWidgetId(s.moduleName) === "omarchy.indicators"
      })
      out.push({ zone: "center", sourceKey: indicators ? indicators.instanceKey : null, reveal: true })
    }
    var seen = {}
    for (var i = 0; i < items.length; i++) {
      var s = items[i]
      if (s && s.claim === "revealed" && !seen[s.region]) {
        seen[s.region] = true
        out.push({ zone: s.region, sourceKey: s.instanceKey, reveal: true })
      }
    }
    if (inlineZone) out.push({ zone: inlineZoneName, sourceKey: null, unfold: inlineZoneName, side: inlineZone.split(":")[1] || "",
      shelf: Object.keys(inlineShelf) })
    return out
  }
  // A moment that lasts longer than ten seconds counts as lasting content;
  // a held inline expansion never does.
  property var zoneFitBorn: ({})
  property var zoneFitAged: ({})
  function zoneFitMomentId(m) { return m.zone + "|" + m.sourceKey + "|" + !!m.unfold + "|" + (m.side || "") }
  function ageMoments() {
    var now = Date.now(), born = {}, aged = {}, next = 0
    for (var m of zoneFitMoments) {
      var id = zoneFitMomentId(m)
      born[id] = zoneFitBorn[id] || now
      if (m.unfold) continue
      var left = born[id] + 10000 - now
      if (left <= 0) aged[id] = true
      else next = next ? Math.min(next, left) : left
    }
    zoneFitBorn = born
    if (!RenderModel.equal(aged, zoneFitAged)) zoneFitAged = aged
    if (next) { zoneFitAge.interval = Math.max(1, next); zoneFitAge.restart() }
    else zoneFitAge.stop()
  }
  onZoneFitMomentsChanged: ageMoments()
  Timer { id: zoneFitAge; onTriggered: barWindow.ageMoments() }
  // A zone's widgets as the fit sees them. With expand (an inline token), the
  // hidden on-demand widgets it shows count as shown, at their measured size:
  // what the zone would be if it expanded inline, the ones on its shelf
  // left out.
  function zoneFitList(model, expand, shelf) {
    var out = []
    for (var i = 0; model && i < model.count; i++) {
      var s = model.get(i)
      if (s && s.fitExtent > 0) out.push({ key: s.instanceKey, extent: s.fitExtent, spill: s.cellSpill })
      else if (s && expand && s.inlineToken === expand && s.presence === "waiting" && s.cellExtent > 0 && !(shelf && shelf[s.instanceKey]))
        out.push({ key: s.instanceKey, extent: s.cellExtent, spill: s.cellSpill })
    }
    return out
  }
  // Everything the fit reads; any change schedules one refit.
  readonly property var zoneFitInputs: {
    var prefs = CellModel.place(barWindow.cellTokens, root.preferencesGlyphSize, true)
    var right = zoneFitList(rightModel)
    right.push({ key: "prefs", extent: prefs.extent, spill: prefs.spill })
    var hidden = inlineHidden
    var aged = zoneFitAged
    return {
      length: root.alongSize(mainStrip),
      inset: barWindow.metrics.screenInset,
      gap: barWindow.metrics.zoneGap,
      momentGap: root.edgeGap,
      gutter: barWindow.cellTokens.gutter,
      notch: notchKeepOut,
      wrap: notchLook,
      left: zoneFitList(leftModel), right: right,
      before: zoneFitList(centerBeginModel), box: zoneFitList(centerModel), after: zoneFitList(centerEndModel),
      dots: { left: hidden.left > 0, center: { start: hidden.centerStart > 0, end: hidden.centerEnd > 0 }, right: hidden.right > 0 },
      moments: zoneFitMoments.filter(function(m) { return !aged[barWindow.zoneFitMomentId(m)] })
    }
  }
  onZoneFitInputsChanged: Qt.callLater(barWindow.refit)
  function zoneFitInput(i, transient) {
    var handle = CellModel.place(barWindow.cellTokens, CellModel.TYPICAL_GLYPH, true)
    return {
      length: i.length, inset: i.inset, gap: i.gap, gutter: i.gutter, momentGap: i.momentGap,
      notch: notchSlotOf(i.notch),
      notchPads: notchSplit,
      boxBefore: SectionsModel.sideOf("center", root.barOptions.centerSide, notchSplit) === "start",
      wrap: i.wrap,
      pad: function(spill) { return barWindow.metrics.endPad(spill) },
      handle: { extent: handle.extent, spill: handle.spill },
      zones: { left: i.left, right: i.right, before: i.before, box: i.box, after: i.after },
      dots: i.dots,
      previous: zoneFitLasting,
      transient: transient && transient.length ? transient : null
    }
  }
  // The inputs of the last fit: unchanged inputs give the same fit, so the
  // model only runs when something it reads has changed.
  property var zoneFitSeen: null
  function refit(force) {
    var i = zoneFitInputs
    if (!(i.length > 0)) return
    if (force !== true && RenderModel.equal(i, zoneFitSeen)) return
    zoneFitSeen = i
    // A moment keeps the lasting fit's places, which hold only on the line
    // they were fitted on: moving the bar mid-moment refits them first.
    var line = i.length + "|" + i.notch
    if (line !== zoneFitLine) {
      zoneFitLine = line
      zoneFitLasting = ZoneFitModel.fit(zoneFitInput(i, null))
    }
    var result = ZoneFitModel.fit(zoneFitInput(i, i.moments))
    // An inline expansion that can't be served (a higher moment needs the
    // room, or a widget measured differently once shown) gives way to the
    // drawer at once, and the bar is fitted again without it.
    if (inlineZone && (result.fallbacks || []).some(function(f) { return f.zone === barWindow.inlineZoneName })) {
      var zone = inlineZoneName, pointed = inlineHovered
      inlineRequest = ""
      inlineApply("")
      if (pointed) drawer.openZone(zone, false)
      return
    }
    if (!i.moments.length) {
      zoneFitLasting = result
      root.reportZoneFit(barWindow.screen ? barWindow.screen.name : "", result.folded)
    }
    if (RenderModel.equal(result, zoneFit)) return
    var folded = {}, yielded = {}, own = {}
    result.folded.left.concat(result.folded.center, result.folded.right).forEach(function(key) { folded[key] = true })
    result.yielded.forEach(function(key) { yielded[key] = true })
    result.ownYielded.forEach(function(key) { own[key] = true })
    zoneFit = result
    if (!RenderModel.equal(folded, zoneFitFolded)) zoneFitFolded = folded
    if (!RenderModel.equal(yielded, zoneFitYielded)) zoneFitYielded = yielded
    if (!RenderModel.equal(own, zoneFitOwn)) zoneFitOwn = own
  }

  // Inline mode: hovering a zone's dots expands its hidden widgets in the
  // bar as a moment (neighbours yield, nothing slides). Requests go through
  // one queue: the pointer has to rest on the dots briefly (a swipe across
  // them expands nothing), and a switch collapses the open zone first and
  // expands the next only once that collapse has settled, so two zones never
  // move at once. An expansion holds while the pointer is on its zone, a
  // panel is open from it, a drag runs or a group drawer is open, then
  // collapses after the exit grace. A zone that can't fit opens its drawer.
  // Requests and the shown expansion are tokens: a zone, or the centre by
  // side ("center:start", "center:end"), whose dots expand independently.
  property string inlineRequest: ""
  property string inlineZone: ""
  readonly property string inlineZoneName: inlineZone.split(":")[0]
  // A centre side asked for or shown holds the indicators' reveal closed,
  // and so do a centre side's dots under the pointer in menu or drawer mode,
  // and the menu or drawer open from them.
  readonly property bool centerInlineBusy: inlineZoneName === "center" || inlineRequest.split(":")[0] === "center"
    || dotsHoverZone === "center" || drawer.showsZone("center")
  // The zone whose dots are under the pointer outside inline mode.
  property string dotsHoverZone: ""
  onCenterInlineBusyChanged: root.centerRevealBlocks = Math.max(0, root.centerRevealBlocks + (centerInlineBusy ? 1 : -1))
  // The dots under the pointer, if any.
  property string inlineHandleZone: ""
  readonly property int inlineIntentMs: 90
  // Long enough for a collapse (slots 120 ms) to finish before the next opens.
  readonly property int inlineSettleMs: root.animationsEnabled ? 170 : 0
  // No expansion before this time: a collapse is still settling.
  property real inlineReadyAt: 0
  // The expansion shown makes neighbours yield: its widgets and dots wait
  // for them (DEMAND-90). Measured before it is shown, as the widgets start
  // growing the moment the zone opens, before the bar is fitted again.
  property bool inlineGiveWay: false
  // The expansion's widgets that did not fit on the bar, by key: they wait
  // on the shelf at its dots (ZONE-97).
  property var inlineShelf: ({})
  // Each zone's on-demand widgets waiting behind its dots (folded ones apart),
  // the centre's also by the side of the box they wait on.
  readonly property var inlineHidden: {
    var out = { left: 0, center: 0, right: 0, centerStart: 0, centerEnd: 0 }
    if (!root.onDemandDots) return out
    for (var s of moduleItems) {
      if (!s || s.presence !== "waiting" || out[s.region] === undefined) continue
      out[s.region]++
      if (s.region === "center") out[s.centerSide === "start" ? "centerStart" : "centerEnd"]++
    }
    return out
  }
  // The pointer on the blank of an arm of the island round the camera.
  property bool armBlankHovered: false
  // An expansion holds while the pointer is anywhere on its zone.
  readonly property bool inlineHovered: inlineZone !== "" && (inlineHandleZone === inlineZone
    || inlineZoneName === "center" && armBlankHovered
    || drawer.overflow && drawer.containsMouse
    || moduleItems.some(function(s) { return s && s.region === barWindow.inlineZoneName && s.hovered && !s.drawerHost }))
  // A drag holds it only while it stays in the zone (or on its dots); it
  // closes on the exit grace once the drag leaves the bar, and at once when
  // the drag reaches another zone, so that zone's dots are never left
  // yielded or hidden under an expansion the drag has moved past.
  readonly property bool inlineDragHere: !!root.barDragSource && root.barDragZone === inlineZoneName
  readonly property bool inlineInteraction: inlineZone !== "" && (inlineDragHere
    || root.barKeys.heldBy(barWindow) && root.barKeys.zone === inlineZoneName
    || (drawer.presenting && !!drawer.groupId)
    || drawer.overflow && drawer.opened && drawer.interactionHeld
    || moduleItems.some(function(s) { return s && s.region === barWindow.inlineZoneName && s.panelOpen }))
  onInlineHoveredChanged: inlineSchedule()
  onInlineInteractionChanged: inlineSchedule()
  function inlineSchedule() {
    inlineCollapse.stop()
    if (!inlineZone || inlineHovered || inlineInteraction) return
    inlineCollapse.interval = Math.max(1, Math.round(root.managedExitSeconds * 1000))
    inlineCollapse.start()
  }
  Timer { id: inlineCollapse; onTriggered: barWindow.inlineAsk("") }
  Connections {
    target: root
    function onBarDragZoneChanged() {
      var asked = (barWindow.inlineZone || barWindow.inlineRequest).split(":")[0]
      if (root.barDragSource && root.barDragZone && asked && root.barDragZone !== asked
          && root.sameWindow(root.barDragWindow, barWindow)) barWindow.inlineAsk("")
    }
  }
  // An expansion opening or closing under a still pointer: once it has
  // settled, the drop is read again where the pointer is.
  Timer {
    id: inlineDragRefresh
    // Past the motion, or two frames for the layout to land without it.
    interval: root.animationsEnabled ? 330 : 40
    onTriggered: root.refreshIconDrag()
  }
  Timer { id: inlineStep; onTriggered: barWindow.inlineAdvance(true) }
  // Show a zone's expansion (or none) and fit the bar in the same step, so
  // its widgets and their neighbours' yields land in the same frame.
  function inlineApply(zone) {
    if (inlineZone === zone) return
    if (inlineZone) inlineReadyAt = Date.now() + inlineSettleMs
    if (!zone) {
      inlineShelf = ({})
      if (drawer.overflow && drawer.opened) drawer.close("immediate")
    }
    inlineZone = zone
    // The dots give way to the widgets; from here the zone's slots hold it.
    if (zone) inlineHandleZone = ""
    refit(true)
    if (root.barDragSource) inlineDragRefresh.restart()
    inlineSchedule()
  }
  function inlineAsk(zone) {
    if (inlineRequest !== zone) { inlineRequest = zone; inlineStep.stop() }
    inlineAdvance(false)
  }
  // One step of the queue towards the request (InlineQueue.js decides);
  // due when the queue's timer fires; settling skipped for the keyboard.
  function inlineAdvance(due, keyboard) {
    var now = Date.now()
    var step = InlineQueue.advance({ request: inlineRequest, zone: inlineZone, readyAt: inlineReadyAt }, {
      now: now, due: due === true, enabled: root.onDemandInline && !root.barHidden,
      intentMs: inlineIntentMs, settleMs: keyboard === true ? 0 : inlineSettleMs, timerRunning: inlineStep.running,
      holdHeld: root.centerSectionRevealHeld && !root.centerSectionHovered
    })
    if (step.collapse) inlineApply("")
    if (step.releaseHold) root.centerSectionRevealHeld = false
    inlineReadyAt = step.readyAt
    if (step.stop) inlineStep.stop()
    if (step.wait > 0) { inlineStep.interval = step.wait; inlineStep.restart() }
    if (step.hold) inlineSchedule()
    if (!step.expand) return
    // Measured now, beside every moment running now.
    var plan = inlinePlan(step.expand)
    if (!plan) {
      inlineRequest = ""
      if (inlineHandleZone === step.expand) drawer.sourceEnter(step.expand.split(":")[0])
      return
    }
    // Not the drawer a drag is coming from: its row drives the drag.
    if (root.managedOwner && !root.managedOwner.dragMount) root.managedOwner.close("immediate")
    inlineGiveWay = plan.giveWay
    inlineShelf = plan.shelf
    inlineApply(step.expand)
    if (Object.keys(plan.shelf).length) drawer.openOverflow(step.expand, false)
  }
  // The widgets of an expansion in bar order: the on-demand ones it shows,
  // and those folded for lack of room.
  function inlineCandidates(token) {
    var zone = token.split(":")[0], out = []
    var models = zone === "left" ? [leftModel] : zone === "right" ? [rightModel] : [centerBeginModel, centerModel, centerEndModel]
    models.forEach(function(model) {
      for (var i = 0; i < model.count; i++) {
        var s = model.get(i)
        if (s && s.inlineToken === token && (s.fitFolded || s.presence === "waiting" && s.cellExtent > 0)) out.push(s.instanceKey)
      }
    })
    return out
  }
  // How the zone would expand beside every other moment running now, worked
  // out before anything moves: the widgets that fit stay on the bar and the
  // rest wait on a shelf at its dots (ZONE-97). Null if not one fits, else
  // { giveWay, shelf }: whether a widget not yielding now would have to, and
  // the shelf's widgets by key.
  function inlinePlan(token) {
    var zone = token.split(":")[0], side = token.split(":")[1] || ""
    var models = zone === "left" ? { left: leftModel } : zone === "right" ? { right: rightModel }
      : { before: centerBeginModel, box: centerModel, after: centerEndModel }
    if (!(zoneFitInputs.length > 0)) return null
    function served(keys) {
      var i = Object.assign({}, zoneFitInputs), shelf = {}
      keys.forEach(function(key) { shelf[key] = true })
      for (var name in models) i[name] = zoneFitList(models[name], token, shelf)
      if (zone === "right") {
        var prefs = CellModel.place(barWindow.cellTokens, root.preferencesGlyphSize, true)
        i.right.push({ key: "prefs", extent: prefs.extent, spill: prefs.spill })
      }
      // The dots stay while anything waits behind them.
      i.dots = Object.assign({}, i.dots)
      if (zone === "center") {
        i.dots.center = Object.assign({}, i.dots.center)
        i.dots.center[side] = keys.length > 0
      } else i.dots[zone] = keys.length > 0
      var moments = i.moments.filter(function(m) { return !m.unfold }).concat([{ zone: zone, sourceKey: null, unfold: zone, side: side, shelf: keys }])
      var result = ZoneFitModel.fit(zoneFitInput(i, moments))
      return (result.fallbacks || []).some(function(f) { return f.zone === zone }) ? null : result
    }
    var plan = ZoneFitModel.splitExpansion(inlineCandidates(token), zone === "right" || side === "start", served)
    if (!plan) return null
    var shelf = {}
    plan.shelf.forEach(function(key) { shelf[key] = true })
    return { giveWay: plan.fit.yielded.some(function(key) { return !zoneFitYielded[key] }), shelf: shelf }
  }
  // The dots: hovering asks for the zone, clicking skips the hover intent.
  // A keyboard move is intent too, and skips the settle after a collapse:
  // the zone it leaves folds while this one grows (DEMAND-38).
  function inlineEnter(zone, clicked, keyboard) {
    inlineHandleZone = zone
    inlineAsk(zone)
    if (clicked && inlineRequest === zone && inlineZone !== zone) {
      inlineStep.stop()
      if (keyboard === true) inlineReadyAt = 0
      inlineAdvance(true, keyboard === true)
    }
  }
  // The zone's expanded widgets in drawn order, grown or not yet.
  function inlineSlots(token) {
    var zone = token.split(":")[0], out = []
    var models = zone === "left" ? [leftModel] : zone === "right" ? [rightModel] : [centerBeginModel, centerModel, centerEndModel]
    models.forEach(function(model) {
      for (var i = 0; i < model.count; i++) {
        var s = model.get(i)
        if (s && s.inlineShown && s.inlineToken === token) out.push(s)
      }
    })
    return out
  }
  function inlineLeave(zone) {
    if (inlineHandleZone === zone) inlineHandleZone = ""
    // Left before it opened: a swipe, not a request.
    if (inlineRequest === zone && inlineZone !== zone) inlineAsk("")
    var name = zone.split(":")[0]
    if (drawer.showsZone(name)) drawer.sourceLeave(name)
    inlineSchedule()
  }
  function inlineCollapseNow() {
    inlineHandleZone = ""
    inlineRequest = ""
    inlineStep.stop()
    inlineCollapse.stop()
    inlineApply("")
  }
  Connections {
    target: root
    function onOnDemandModeChanged() { barWindow.inlineCollapseNow() }
    function onBarHiddenChanged() { if (root.barHidden) barWindow.inlineCollapseNow() }
  }
  // A zone drawer (keyboard, IPC or the fallback) takes the zone's widgets.
  Connections {
    target: drawer
    function onPresentingChanged() { if (drawer.presenting && !drawer.groupId && !drawer.overflow) barWindow.inlineCollapseNow() }
    function onZoneChanged() { if (drawer.presenting && !drawer.groupId && !drawer.overflow) barWindow.inlineCollapseNow() }
  }
  Models.ObjectModel { id: leftModel }
  Models.ObjectModel { id: centerBeginModel }
  Models.ObjectModel { id: centerModel }
  Models.ObjectModel { id: centerEndModel }
  Models.ObjectModel { id: rightModel }
  RetainedStore {
    id: widgetStore
    factory: Component {
      ModuleSlot {
        homeWindow: barWindow
      }
    }
  }
  // The models a zone draws from, in bar order: under the Notch style's
  // camera each ear is one model, so it draws, fits and wraps as one run.
  function zoneModels(zone) {
    return (notchLook ? [zone] : root.zoneLists(zone)).map(function(name) { return widgetModels[name] })
  }
  function reconcileWidgets() {
    var records = RenderModel.records(root.layoutConfig, notchLook, root.barOptions.centerSide)
    widgetStore.reconcile(records)
    var partition = RenderModel.split(records)
    var keys = {}
    for (var list of SectionsModel.lists) {
      var into = notchLook ? RenderModel.zoneOf(list, true, root.barOptions.centerSide) : list
      keys[into] = (keys[into] || []).concat(partition[list])
    }
    var models = [], lists = []
    // On-demand widgets draw as one run at their dots (ZoneOrderModel).
    var managed = function(item) { return item.managed }
    for (var name of SectionsModel.lists) {
      models.push(widgetModels[name])
      lists.push(ZoneOrderModel.arrange((keys[name] || []).map(function(key) { return widgetStore.get(key) }).filter(function(item) { return !!item }), managed, name, notchLook,
        SectionsModel.sideOf(name, root.barOptions.centerSide, notchSplit)))
    }
    var items = records.map(function(record) { return widgetStore.get(record.key) }).filter(function(item) { return !!item })
    RenderModel.reconcileLists(models, lists, widgetStore)
    if (!RenderModel.sameItems(moduleItems, items)) moduleItems = items
    widgetStore.sweep()
  }
  Connections {
    target: root
    function onLayoutConfigChanged() { barWindow.reconcileWidgets() }
  }
  // The notch draws on-demand runs at the zones' far ends.
  onNotchLookChanged: reconcileWidgets()
  // Center's widgets change ears with it (ZONE-96), and beside the camera
  // the box's on-demand run changes ends.
  readonly property string centerSide: root.barOptions.centerSide
  onCenterSideChanged: if (notchLook || notchSplit) reconcileWidgets()
  onNotchSplitChanged: if (centerSide === "left") reconcileWidgets()
  Component.onCompleted: { reconcileWidgets(); syncStrip(true); if (!notchPending) notchWaitOver = true; mappedBlur = blurEnabled; root.noteExtent(screen ? screen.name : "", extent) }
  onExtentChanged: root.noteExtent(screen ? screen.name : "", extent)

  // Keep the Wayland surface stable across drawer opens/closes. Only the
  // input region and drawer visibility change; no full-bar buffer resize.
  readonly property real effectPadding: 64
  readonly property real drawerExtent: drawer.thickness + drawer.gap + effectPadding
    + (root.onDemandMenu || root.groups.some(function(g) { return ManagedModel.groupMenu(g) }) ? Math.max(Style.space(300), menuReach) : 0)
    // Beside a side bar a submenu opens past the menu.
    + (root.onDemandMenu && root.vertical ? Style.space(320) : 0)
  // A zone's menu can be longer than a group's: the room grows to the
  // longest one opened yet, within the screen, and stays while menus are
  // in use, so opening and closing them doesn't resize the bar's surface
  // each time. It goes back once none has been open for a while: kept for
  // the session, a long menu left a near full-screen surface that every
  // frame the bar animates redraws.
  property real menuReach: 0
  readonly property real menuNeed: drawer.opened && drawer.namedMenu && !root.vertical ? drawer.desiredCross + drawer.gap + root.edgeGap : 0
  onMenuNeedChanged: {
    var room = screen ? screen.height - extent - effectPadding : menuNeed
    var next = Math.min(Math.ceil(menuNeed), room)
    if (next > menuReach) menuReach = next
    if (menuNeed > 0) menuShrink.stop()
    else if (menuReach > 0) menuShrink.restart()
  }
  Timer {
    id: menuShrink
    interval: 3000
    onTriggered: if (drawer.opened) restart(); else barWindow.menuReach = 0
  }

  // Hiding slides the strip past its screen edge instead of unmapping the
  // bar (stripAway). Unmapping frees the layer surface and the whole scene
  // graph, so every reveal has to rebuild them — new surface, re-shaped
  // glyphs, re-uploaded textures — which measures ~150ms against ~20ms to
  // tear down. Keeping the surface alive makes showing only a slide.
  // A top bar that can't tell its notch yet waits for Hyprland's mode before
  // it maps (NotchModel.pending), so it maps at its full height instead of
  // growing once windows are laid out; two seconds at most, once.
  visible: !remapping && (notchWaitOver || !notchPending)
  readonly property var panelMode: root.panelModeFor(screen)
  readonly property bool notchPending: !!screen && NotchModel.pending(root.displayCutouts, root.position, screen.name, screen.width, screen.height, screen.devicePixelRatio, panelMode)
  property bool notchWaitOver: false
  onNotchPendingChanged: if (!notchPending) notchWaitOver = true
  Timer { interval: 2000; running: barWindow.notchPending && !barWindow.notchWaitOver; onTriggered: barWindow.notchWaitOver = true }
  // The camera notch on this screen, or null; panelMode keeps it in step
  // with Hyprland's answer.
  readonly property var notch: { var m = panelMode; return root.notchFor(screen) }
  // The gap a horizontal bar keeps around a camera at the top of its
  // screen: the camera plus the inset a zone keeps from a screen edge on
  // each side. The Notch style's two sides grow out of it (their black runs
  // on to the camera); otherwise it splits the centre (notchSplit): Left of
  // center ends at the camera, the box and Right of center start past it.
  readonly property real notchKeepOut: !root.vertical && !!notch ? notch.width + barWindow.metrics.screenInset * 2 : 0
  readonly property bool notchSplit: !root.vertical && !!notch && !notchLook
  // The fit's notch slot. The Notch style: the keep-out less the end pads
  // and zone gaps its two sides add around it. Otherwise the keep-out
  // itself; the fit adds the end pads of the centre's cells on either side
  // (notchPads).
  function notchSlotOf(keepOut) {
    if (!(keepOut > 0)) return 0
    return notchLook ? Math.max(1, keepOut - 2 * (barWindow.metrics.endPad(0) + barWindow.metrics.zoneGap)) : keepOut
  }
  // The notch's zones grow out of this screen's camera, flush with its top.
  readonly property bool notchLook: root.notchMode && !!notch
  // The camera's edges along the strip.
  readonly property real notchLeft: notchLook ? (width - notch.width) / 2 : 0
  readonly property real notchRight: notchLook ? (width + notch.width) / 2 : 0
  // How far each zone runs on under the camera, so the black it springs out
  // with never parts from it: the spring's overshoot stays within it, and
  // a zone as tall as the camera covers its round corner once out.
  readonly property real notchTuck: {
    if (!notchLook) return 0
    var c = NotchModel.cornersOf(notch, notch.width)
    return Math.max(Style.space(6), Math.ceil(c.shoulder + c.radius) + 1)
  }
  readonly property real notchOvershoot: Style.space(4)
  // Each zone's length from inside the camera out, reported by the bar's
  // contents: how far it slides to hide in the notch.
  property real leftReach: 0
  property real rightReach: 0
  // A wrapped zone's second row, along the bar from the screen edge (0: none).
  property real leftRow: 0
  property real rightRow: 0
  // The second row on a card's side of the camera, which the card keeps
  // clear of as it does an open drawer (TooltipModel.place).
  function wrapRowNear(box) {
    var leftSide = box.x + box.width / 2 < width / 2, along = leftSide ? leftRow : rightRow
    if (!notchLook || !(along > 0)) return null
    return { x: leftSide ? barWindow.metrics.screenInset : width - barWindow.metrics.screenInset - along, y: mainStrip.y + root.barSize,
      width: along, height: root.barSize, vertical: false }
  }
  // The strip is at least as tall as the notch, so no window peeks out
  // beside the camera; widgets stay centred in it (at the top on the notch,
  // where the zones are only as tall as the bar). A flat bar there is
  // exactly as tall as the camera, large or small (notchFit, ZONE-90): its
  // cells are the large bar's along it, as thick as the camera leaves room for.
  readonly property int extent: notchLook ? Math.max(root.barSize, notch.height)
    : notchFit ? notch.height : notchWrap ? Math.ceil(barSize + root.edgeGap * 2)
    : Math.max(root.barExtent, notch ? notch.height : 0)
  readonly property bool notchFit: root.fitsNotch(notch)
  readonly property bool notchWrap: root.wrapsNotch(notch)
  // This bar's thickness and its cells, and its sizes from them (metricsOf).
  readonly property int barSize: notchFit ? notch.height
    : notchWrap ? NotchModel.wrapThickness(notch, root.barSize, root.edgeGap) : root.barSize
  readonly property var cellTokens: notchFit ? root.notchTokensFor(notch)
    : barSize > root.barSize ? root.notchTokensFor({ height: barSize }) : root.cellTokens
  readonly property var metrics: CellModel.metrics(cellTokens, root.metricsLook, barSize, extent)
  // The screen's rounded top corners, which the outer surfaces follow a gap
  // off (LOOK-147, LOOK-148); null where the screen has none. A side bar
  // reads them from the same panel, as a top bar would meet it.
  readonly property var screenTop: { var m = panelMode; return root.vertical ? root.notchFor(screen, "top") : notch }
  readonly property var outerCorners: screenTop && !notchLook && !root.flat
    ? NotchModel.outerCorners(screenTop, root.edgeGap, root.islandRounding, barSize) : null
  // The shelf open on this bar (ManagedDrawer shelf, on-demand-drawers.md
  // DEMAND-122): the surface it hangs from and the corners of it that it
  // squares, where it joins flush with the surface's end or runs past it.
  property var shelfJoin: null
  function shelfSquares(surface, corner) {
    var j = shelfJoin
    return !!j && !!surface && j.surface === surface && j.corners.indexOf(corner) >= 0
  }
  // The surface a shelf for `zone` hangs from, along the bar in the window's
  // coordinates: { item, start, end, radius, hang }. The island under
  // `along` (the cell it hangs from, when known: a notch's ear), else its
  // zone's island, the floating bar, or a flat bar's whole length (no item,
  // square ends). `hang` is that surface's own ends; start and end are where
  // its edge really stops: for an ear the band's ends, since its black runs
  // on through the camera and the other ear, and for an arm of the island
  // round the camera that island's ends.
  function shelfHost(zone, along) {
    function ends(item) {
      var p = item.mapToItem(contentItem, 0, 0)
      var start = root.vertical ? p.y : p.x
      return { start: start, end: start + root.alongSize(item) }
    }
    function span(island) {
      var own = ends(island), edge = island.paintedBy ? ends(island.paintedBy) : own
      if (island.notchSide) {
        var camera = ends(cameraShape)
        edge = { start: Math.min(own.start, camera.start + cameraShape.sS), end: Math.max(own.end, camera.end - cameraShape.sE) }
        for (var key in zoneIslands) {
          var ear = zoneIslands[key]
          if (!ear || !ear.visible || !ear.notchSide) continue
          var e = ends(ear)
          edge = { start: Math.min(edge.start, e.start), end: Math.max(edge.end, e.end) }
        }
      }
      return { item: island, start: edge.start, end: edge.end, radius: root.islandRounding, hang: own }
    }
    if (root.islands) {
      var islands = zoneIslands || {}
      if (along !== undefined) {
        for (var key in islands) {
          var island = islands[key]
          if (!island || !island.visible) continue
          var s = span(island)
          if (along >= s.hang.start && along <= s.hang.end) return s
        }
      }
      if (islands[zone] && islands[zone].visible) return span(islands[zone])
    } else if (!root.flat) return span(notchWrap ? wrapSurface : floatSurface)
    return { item: null, start: 0, end: root.alongSize(barWindow), radius: 0 }
  }
  // Those corners where they are drawn now, in `item`'s coordinates:
  // [{ corner, x, y, r }] for CellModel.nestedCorners, so a highlight or a
  // drop outline in one nests its own corner in it (LOOK-150). The same
  // surfaces and corners as the radii set below.
  function outerArcs(item) {
    if (!screenTop || notchLook || !item) return []
    // A flat bar has no corner of its own: it runs into the screen's.
    var r = root.flat ? screenTop.screenRadius : outerCorners.top
    var out = []
    function add(surface, corner) {
      if (!surface || !surface.visible || !(surface.width > 0)) return
      var p = surface.mapToItem(item, corner === "tr" ? surface.width : 0, 0)
      out.push({ corner: corner, x: p.x, y: p.y, r: r })
    }
    var end = root.position === "right" ? "tr" : "tl"
    if (root.flat) {
      add(mainStrip, end)
      if (!root.vertical) add(mainStrip, "tr")
    } else if (root.islands) {
      var islands = zoneIslands || {}
      add(islands.left, end)
      if (!root.vertical) add(islands.right, "tr")
    } else if (notchWrap) {
      add(wrapSurface, "tl")
      add(wrapSurface, "tr")
    } else if (root.vertical) add(floatSurface, end)
    return out
  }
  // Hidden for a moment to remap (a blur change, a screen move). Widgets read
  // as invisible meanwhile, so the window freezes its slots' measurements
  // first and thaws them once the widgets have reported their sizes again.
  readonly property bool remapping: remapGuard.remapping || blurRemap.running
  property bool layoutFrozen: false
  function freezeLayout() { layoutFrozen = true; layoutThaw.stop(); layoutThawFallback.restart() }
  onRemappingChanged: {
    if (!remapping && layoutFrozen) layoutThaw.restart()
    // The new surface asks for the keyboard as the mode did on entering
    // (Exclusive, then OnDemand), and the keys' grab the unmap cleared
    // starts again once it has it (onKeysWindowActiveChanged).
    if (remapping) keysGrabReady = false
    else if (wantsKeys) { keysFocusPrimed = false; keysPrimeTries = 0; keysPrime.restart() }
  }
  Timer { id: layoutThaw; interval: 250; onTriggered: if (!barWindow.remapping) barWindow.layoutFrozen = false }
  // A screen move that settles without a remap still thaws.
  Timer { id: layoutThawFallback; interval: 2000; onTriggered: if (!barWindow.remapping) barWindow.layoutFrozen = false }
  // The remap guard waits 200 ms after the screen moves (and for the
  // pointer to leave) before it hides the window; freeze on the move itself.
  Connections {
    target: barWindow.screen
    ignoreUnknownSignals: true
    function onXChanged() { barWindow.freezeLayout(); screenSettle.restart() }
    function onYChanged() { barWindow.freezeLayout(); screenSettle.restart() }
  }
  // On the notch, windows stop under the camera even while the bar hides.
  exclusionMode: root.barHidden && !notchLook ? ExclusionMode.Ignore : ExclusionMode.Normal
  exclusiveZone: notchLook ? (root.barHidden || root.autoHide ? notch.height : extent)
    : root.barHidden || root.autoHide ? 0 : extent

  // Autohide overlays windows without reserving space. The surface stays
  // mapped and its content slides past the screen edge, leaving a thin edge
  // strip in the input region to catch the pointer and slide it back.
  // Switched off (bar-off), the strip slides away the same way with no edge
  // strip, so widget activity can still peek (stripAway, DEMAND-14).
  readonly property bool autoHideActive: root.autoHide && !root.barHidden
  readonly property bool stripAway: autoHideActive || root.barHidden
  readonly property bool autoHideHeld: windowHover.hovered || edgeHover.hovered || drawer.opened
    || (!!root.activePopout && root.sameWindow(root.targetWindow(root.activePopout), barWindow))
    || !!root.barDragSource || root.barDragSettling || root.barMoveActive || preferencesPane.opened || root.toggleHeld
    || root.barKeys.heldBy(barWindow) || root.cliShown
  property bool autoHideRevealed: false
  onAutoHideHeldChanged: {
    if (autoHideHeld) {
      autoHideDelay.stop()
      autoHideRevealed = true
    } else {
      autoHideDelay.restart()
    }
  }
  Timer {
    id: autoHideDelay
    interval: 400
    onTriggered: if (!barWindow.autoHideHeld) barWindow.autoHideRevealed = false
  }
  readonly property real autoHideDistance: extent + root.surfaceEffects.shadowSize + Style.space(8)
  // Per-zone layers between the islands and the widgets, where bar item
  // highlights are drawn so a widget's own clipped slot cannot cut them.
  property var highlightLayers: ({})
  property var zoneIslands: ({})
  function registerHighlight(zone, layer, island) {
    var layers = Object.assign({}, highlightLayers), islands = Object.assign({}, zoneIslands)
    layers[zone] = layer
    islands[zone] = island
    highlightLayers = layers
    zoneIslands = islands
  }
  // Widgets brought out by activity, each on its own badge (PeekBadge),
  // the latest last: { key: item }, in peekOrder. One timer ends them; new
  // activity extends it. The strip itself stays away.
  property var peekItems: ({})
  property bool badgesOut: false
  ListModel { id: peekOrder }
  function peekKey(item) { return item.groupHeader ? "group:" + item.entry.powerbarGroupId : String(item.instanceKey || "") }
  function peek(item) {
    if (!stripAway || !item) return
    var key = peekKey(item)
    if (!key) return
    var items = Object.assign({}, peekItems)
    items[key] = item
    peekItems = items
    var known = false
    for (var i = 0; i < peekOrder.count; i++) if (peekOrder.get(i).key === key) known = true
    if (!known) peekOrder.append({ key: key })
    if (item.region === "right") peekRight = item
    else peekLeft = item
    peekClear.stop()
    badgesOut = true
    peekEnd.restart()
  }
  // On the notch one badge on each side of the camera: its latest widget.
  property Item peekLeft: null
  property Item peekRight: null
  Timer { id: peekEnd; interval: root.autoHidePeekMs; onTriggered: { barWindow.badgesOut = false; peekClear.restart() } }
  // Once the badges have slid away.
  Timer {
    id: peekClear
    interval: 260
    onTriggered: {
      peekOrder.clear()
      barWindow.peekItems = ({})
      barWindow.peekLeft = null
      barWindow.peekRight = null
    }
  }
  readonly property bool peeking: badgesOut && peekOrder.count > 0
  // Out over the screen: always, unless it autohides or is switched off;
  // then only while autohide reveals it.
  readonly property bool stripRevealed: autoHideActive && autoHideRevealed
  readonly property bool autoHideShown: !stripAway || stripRevealed
  property real autoHideOffset: 0
  // A drawer opening or closing under a tooltip moves it clear. A tooltip
  // on a drawer's row (the keyboard's name card after a search opened the
  // group) is placed again once the drawer has its final size and scale:
  // at the start of the opening it is still growing, so the row is not yet
  // where it settles. One reposition per change batch, never per frame.
  function reanchorTooltip() { if (tooltipWindow.visible) tooltipAnchor.updateAnchor() }
  // A tooltip moved to another target, resized for its text, is placed
  // anew (moveTooltip).
  Connections {
    target: root
    function onTooltipTargetChanged() { Qt.callLater(barWindow.reanchorTooltip) }
    function onTooltipTextChanged() { Qt.callLater(barWindow.reanchorTooltip) }
  }
  // A card follows its widget while it moves (a zone growing under the
  // keyboard's cursor, KEYS-79).
  GeometryObserver {
    target: tooltipWindow.visible && root.targetBelongsToWindow(root.tooltipTarget, barWindow) ? root.tooltipTarget : null
    host: barWindow.contentItem
    onChanged: Qt.callLater(barWindow.reanchorTooltip)
  }
  Connections {
    target: drawer
    function onOpenedChanged() { Qt.callLater(barWindow.reanchorTooltip) }
    function onSteppedAsideChanged() { Qt.callLater(barWindow.reanchorTooltip) }
    function onRevealChanged() { if (drawer.reveal >= 0.999 || drawer.reveal <= 0.001) Qt.callLater(barWindow.reanchorTooltip) }
    function onXChanged() { Qt.callLater(barWindow.reanchorTooltip) }
    function onYChanged() { Qt.callLater(barWindow.reanchorTooltip) }
    function onWidthChanged() { Qt.callLater(barWindow.reanchorTooltip) }
    function onHeightChanged() { Qt.callLater(barWindow.reanchorTooltip) }
  }
  // On the notch the strip stays and each zone slides sideways into the
  // camera: out while the bar is revealed.
  function zoneOut(zone) { return autoHideShown }
  property real leftShift: 0
  property real centerShift: 0
  property real rightShift: 0
  // The strip slides out answering the pointer and away a little faster
  // (MotionModel.stripMs, LOOK-104, 105). Durations read through bindings
  // raced the slide's own binding and could start a slide with the other's
  // duration, so the motions start together here, once the state has settled.
  readonly property string stripState: [autoHideShown, autoHideDistance,
    notchLook, zoneOut("left"), zoneOut("right"), leftReach, rightReach].join("|")
  onStripStateChanged: Qt.callLater(barWindow.syncStrip)
  function syncStrip(now) {
    if (notchLook) {
      slideStrip(offsetMotion, 0, 0, true)
      slideStrip(centerMotion, 0, 0, true)
      slideNotch(leftMotion, zoneOut("left") ? 0 : leftReach, now)
      slideNotch(rightMotion, zoneOut("right") ? 0 : rightReach, now)
      return
    }
    slideStrip(offsetMotion, autoHideShown ? 0 : autoHideDistance, MotionModel.stripMs(autoHideShown, false), now)
    slideStrip(leftMotion, 0, 0, true)
    slideStrip(centerMotion, 0, 0, true)
    slideStrip(rightMotion, 0, 0, true)
  }
  function slideStrip(motion, to, ms, now) {
    if (motion.running && motion.to === to) return
    motion.stop()
    if (now === true || !root.animationsEnabled) { barWindow[motion.property] = to; return }
    if (barWindow[motion.property] === to) return
    motion.duration = ms
    motion.to = to
    motion.start()
  }
  // A zone springs out of the camera, a few pixels past its place and back
  // (the tuck hides the overshoot), and slips in faster (MotionModel.stripMs).
  // Already hidden, it follows a change in its length at once.
  function slideNotch(motion, to, now) {
    if (motion.running && motion.to === to) return
    var from = barWindow[motion.property]
    if (now === true || !root.animationsEnabled || (!motion.running && from > 0.5 && to > 0)) {
      motion.stop()
      barWindow[motion.property] = to
      return
    }
    if (from === to) return
    motion.stop()
    var out = to < from
    motion.easing.type = out ? Easing.OutBack : Easing.OutCubic
    motion.easing.overshoot = out ? NotchModel.backOvershoot(from - to, notchOvershoot) : 1.70158
    motion.duration = MotionModel.stripMs(out, true)
    motion.to = to
    motion.start()
  }
  NumberAnimation { id: offsetMotion; target: barWindow; property: "autoHideOffset"; easing.type: Easing.OutCubic }
  NumberAnimation { id: leftMotion; target: barWindow; property: "leftShift"; easing.type: Easing.OutCubic }
  NumberAnimation { id: centerMotion; target: barWindow; property: "centerShift"; easing.type: Easing.OutCubic }
  NumberAnimation { id: rightMotion; target: barWindow; property: "rightShift"; easing.type: Easing.OutCubic }
  // The centre's offset from the middle so zones keep their gap (docs/behavior/layout-zones.md).
  property real fitShift: zoneFit ? zoneFit.centerShift : 0
  Behavior on fitShift {
    enabled: root.animationsEnabled
    NumberAnimation { duration: 200; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.77, 0, 0.175, 1, 1, 1] }
  }
  function shiftX(amount) { return root.position === "left" ? -amount : root.position === "right" ? amount : 0 }
  function shiftY(amount) { return root.position === "top" ? -amount : root.position === "bottom" ? amount : 0 }
  // A zone's slide: past the screen edge, or on the notch sideways into the camera.
  function slideX(zone, amount) { return notchLook ? (zone === "left" ? amount : zone === "right" ? -amount : 0) : shiftX(amount) }
  function slideY(zone, amount) { return notchLook ? 0 : shiftY(amount) }
  readonly property real autoHideEdge: 2
  // Mapping a surface stalls the bar's frames for a moment, so the keyboard
  // mode's own surface (the key legend) and any tooltip
  // wait until the bar has slid out: the slide is what the eye is on.
  readonly property bool sliding: notchLook ? (zoneOut("left") && leftShift > 0.5) || (zoneOut("right") && rightShift > 0.5)
    : autoHideOffset > 0.5

  // Powerbar's own screen-move remap (Omarchy's ScreenMoveRemap, which
  // Omarchy removed in r7569), waiting as the blur remap does: when the
  // screen moves within the layout, Hyprland leaves the mapped surface at
  // its old place until it is unmapped and mapped again. Positions settle
  // for 200 ms, then the remap waits until the pointer is off the bar
  // (LOOK-151): the unmap hands a still pointer to Omarchy's background,
  // whose double click opens the wallpaper selector.
  QtObject {
    id: remapGuard
    property bool remapping: false
    property bool pending: false
    function whenFree() {
      if (!pending || windowHover.hovered) return
      pending = false
      barWindow.freezeLayout()
      remapping = true
    }
  }
  Timer { id: screenSettle; interval: 200; onTriggered: { remapGuard.pending = true; remapGuard.whenFree() } }
  // Unmapped for a beat, so the compositor sees the unmap before the map.
  Timer { interval: 50; running: remapGuard.remapping; onTriggered: remapGuard.remapping = false }
  // Omarchy's glassy background blurs too.
  readonly property bool blurEnabled: !root.notchMode && (root.surfaceEffects.blur || root.glassy)
  // A remap unmaps the surface, and Hyprland gives the pointer to what lies
  // under it (Omarchy's background, whose double click opens the wallpaper
  // selector) and hands it back only when the pointer moves. A double click
  // that cycled the bar to or from glassy sent the next one, pointer still,
  // to the wallpaper. So the remap waits until the pointer is off the bar
  // (LOOK-127).
  // The blur the mapped surface's namespace has; a change undone before the
  // pointer left needs no remap.
  property bool mappedBlur: false
  onVisibleChanged: if (visible) mappedBlur = blurEnabled
  property bool blurRemapPending: false
  onBlurEnabledChanged: if (visible) { blurRemapPending = true; blurRemapWhenFree() }
  function blurRemapWhenFree() {
    if (!blurRemapPending || windowHover.hovered) return
    blurRemapPending = false
    if (!visible || blurEnabled === mappedBlur) return
    freezeLayout()
    blurRemap.restart()
  }
  Connections {
    target: windowHover
    function onHoveredChanged() { barWindow.blurRemapWhenFree(); remapGuard.whenFree() }
  }
  // The layer-shell namespace is fixed at map time. Remap only for an
  // explicit blur preference change, never for drawer transitions.
  Timer { id: blurRemap; interval: 60 }

  anchors {
    top: root.position === "top" || root.vertical
    bottom: root.position === "bottom" || root.vertical
    left: root.position === "left" || !root.vertical
    right: root.position === "right" || !root.vertical
  }

  implicitWidth: root.vertical ? extent + drawerExtent : 0
  implicitHeight: root.vertical ? 0 : extent + drawerExtent
  color: "transparent"
  surfaceFormat.opaque: false
  WlrLayershell.namespace: blurEnabled ? "powerbar" : "powerbar-clear"
  WlrLayershell.layer: WlrLayer.Top

  // The keyboard: a keyboard-opened drawer's, or the keyboard mode's cursor
  // (not while a panel it opened has the keys).
  // Not during a hand-off either: the keys go to whatever the press opened
  // while the mode waits to see what it was (BarKeys.here).
  readonly property bool keysHere: root.barKeys.heldBy(barWindow) && !root.barKeys.suspended && !root.barKeys.handOff
  // A drawer opened for the keys (a click pins it too) wants them when the
  // keyboard mode is elsewhere; not while it stands aside for its member's
  // panel: Hyprland sends every pointer event to an Exclusive surface, so
  // the panel got none.
  readonly property bool drawerKeys: !root.barKeys.heldBy(barWindow) && drawer.opened && drawer.keyboardMode && !drawer.steppedAside
  readonly property bool wantsKeys: keysHere || drawerKeys
  // Focus back (DEMAND-104): a drawer pinned by a click that closes on its
  // timer gives the keys back to the window that had them when it took
  // them, since the bar letting go of the keys focuses no window by itself.
  // Only for the timer: an outside click focuses what it lands on
  // (DEMAND-25), and Esc or a second click leave the pointer on the bar.
  // The window's Hyprland address ("0x…") when the drawer took the keys,
  // kept until it closes (not lost to a moment without a focused window,
  // such as back from a member's panel).
  property string keysTakenFrom: ""
  onDrawerKeysChanged: if (drawerKeys) keysTakenFrom = hyprAddress(Hyprland.activeToplevel) || keysTakenFrom
  function hyprAddress(toplevel) {
    var address = toplevel ? String(toplevel.address || "") : ""
    if (address && !/^0x/i.test(address)) address = "0x" + address
    return /^0x[0-9a-f]+$/i.test(address) ? address : ""
  }
  // Once the bar has stopped asking for the keys, and only if the window is
  // still there on a shown workspace (focusing it must not switch one).
  // Newer Omarchy runs Hyprland on Lua, where a dispatch is Lua.
  function returnFocus(address) {
    if (!address || barWindow.keyboardFocusMode !== WlrKeyboardFocus.None) return
    var target = (Hyprland.toplevels ? Hyprland.toplevels.values : []).find(function(t) { return barWindow.hyprAddress(t) === address })
    if (!target || (target.workspace && !target.workspace.active)) return
    Hyprland.dispatch(Hyprland.usingLua === true ? 'hl.dsp.focus({window = hl.get_window("address:' + address + '")})'
      : "focuswindow address:" + address)
  }
  // A moment after the close, so the layer's release of the keys reaches
  // Hyprland before the focus request.
  Timer { id: focusBack; interval: 50; property string address: ""; onTriggered: barWindow.returnFocus(address) }
  // As Omarchy's keyboard panels do: Exclusive takes the keyboard, then
  // OnDemand keeps it. Exclusive alone would send every click to the bar,
  // so a click elsewhere could never clear the mode's grab (keysGrab) or a
  // drawer's, and the click would not reach the window either.
  property bool keysFocusPrimed: false
  property int keysPrimeTries: 0
  onKeysHereChanged: keysGrabReady = keysHere && keysWindowActive
  onWantsKeysChanged: { keysFocusPrimed = false; keysPrimeTries = 0; if (wantsKeys) keysPrime.restart(); else { keysPrime.stop(); keysKick.stop() } }
  // Right after the mode takes the keyboard (entering, or back from a panel
  // or a hand-off) it can be taken away: a closing panel hands focus back
  // to the window that had it before, after its fade-out. Asking for
  // Exclusive again while already Exclusive sends nothing, so the bar drops
  // to OnDemand for a moment and asks anew, a few times. Only then: a
  // window opened later is a destination and ends the mode (BarKeys).
  readonly property bool keysWindowActive: keyCatcherItem.Window.active
  Timer {
    id: keysPrime
    interval: 200
    onTriggered: {
      if (barWindow.wantsKeys && !barWindow.keysWindowActive && barWindow.keysPrimeTries < 6) {
        barWindow.keysPrimeTries++
        barWindow.keysFocusPrimed = true
        keysKick.restart()
        return
      }
      barWindow.keysFocusPrimed = barWindow.wantsKeys
    }
  }
  Timer { id: keysKick; interval: 50; onTriggered: if (barWindow.wantsKeys) { barWindow.keysFocusPrimed = false; keysPrime.restart() } }

  // While the keyboard mode is on this bar, it alone decides: a drawer it
  // entered must not hold the keys while a panel it opened has them.
  // A pointer drag does not take the keyboard: a layer that asks for it
  // (Exclusive) mid-press loses the press, and the drag drops at once
  // (DRAG-42). Esc cancels a drag only while the keyboard mode is here.
  readonly property int keyboardFocusMode: wantsKeys
    ? (keysFocusPrimed ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.Exclusive) : WlrKeyboardFocus.None
  WlrLayershell.keyboardFocus: keyboardFocusMode
  // On the notch only the zones and the camera take the pointer: the bar's
  // empty stretches to the screen edges let it through. The camera does
  // whether or not the bar autohides, so a double click on it reaches the
  // bar (LOOK-133), not Omarchy's background and its wallpaper selector.
  mask: Region {
    x: mainStrip.x; y: mainStrip.y
    width: barWindow.notchLook ? 0 : mainStrip.width
    height: barWindow.notchLook ? 0 : mainStrip.height
    Region {
      item: barWindow.notchLook ? null : autoHideStrip
      intersection: Intersection.Combine
    }
    // On the notch the camera reveals the bar in its own shape (NotchShape):
    // the screen beside its round corners stays the windows'. The band over
    // its shoulders, where the top edge curves into it, is the full width.
    Region {
      readonly property real span: barWindow.notchRight - barWindow.notchLeft
      readonly property var corners: NotchModel.cornersOf(barWindow.notch, span)
      readonly property bool on: barWindow.notchLook
      x: barWindow.notchLeft + Math.round(corners.shoulder)
      y: 0
      width: on ? span - Math.round(corners.shoulder) * 2 : 0
      height: on ? barWindow.notch.height : 0
      bottomLeftRadius: Math.round(corners.radius)
      bottomRightRadius: Math.round(corners.radius)
      intersection: Intersection.Combine
    }
    Region {
      x: barWindow.notchLeft
      y: 0
      width: barWindow.notchLook ? barWindow.notchRight - barWindow.notchLeft : 0
      height: barWindow.notchLook ? Math.ceil(NotchModel.cornersOf(barWindow.notch, barWindow.notchRight - barWindow.notchLeft).shoulder) : 0
      intersection: Intersection.Combine
    }
    Region {
      x: barWindow.notchLeft + barWindow.notchTuck - barWindow.leftReach + barWindow.leftShift
      y: mainStrip.y
      width: barWindow.notchLook ? Math.max(0, barWindow.leftReach - barWindow.leftShift) : 0
      height: root.barSize
      intersection: Intersection.Combine
    }
    Region {
      x: barWindow.notchRight - barWindow.notchTuck
      y: mainStrip.y
      width: barWindow.notchLook ? Math.max(0, barWindow.rightReach - barWindow.rightShift) : 0
      height: root.barSize
      intersection: Intersection.Combine
    }
    Region {
      x: barWindow.metrics.screenInset
      y: mainStrip.y + root.barSize
      width: barWindow.notchLook ? barWindow.leftRow : 0
      height: root.barSize
      intersection: Intersection.Combine
    }
    Region {
      x: barWindow.width - barWindow.metrics.screenInset - barWindow.rightRow
      y: mainStrip.y + root.barSize
      width: barWindow.notchLook ? barWindow.rightRow : 0
      height: root.barSize
      intersection: Intersection.Combine
    }
    // During a drag the strip and its slack take the pointer, so a release
    // there is the bar's (DRAG-23) and nothing else takes the pointer
    // from the drag before it leaves them (DRAG-77).
    Region {
      readonly property bool on: root.barDragWindow === barWindow && !!root.barDragSource
      readonly property var band: DragModel.stripBand(barWindow, root.position, barWindow.metrics.extent, root.barSize * 0.6)
      x: band.x; y: band.y
      width: on ? band.width : 0
      height: on ? band.height : 0
      intersection: Intersection.Combine
    }
    // A drawer stepped aside for a member's panel takes no clicks.
    Region {
      x: drawer.x; y: drawer.y
      width: drawer.opened && !drawer.steppedAside ? drawer.width : 0
      height: drawer.opened && !drawer.steppedAside ? drawer.height : 0
      intersection: Intersection.Combine
    }
    Region {
      x: submenu.x; y: submenu.y
      width: submenu.opened && !submenu.steppedAside ? submenu.width : 0
      height: submenu.opened && !submenu.steppedAside ? submenu.height : 0
      intersection: Intersection.Combine
    }
  }
  // While the keyboard mode lasts, a click anywhere off the bar and its
  // drawer, on any monitor, ends it (as a click outside dismisses
  // Omarchy's keyboard panels), so the keys are never trapped. The
  // compositor keeps the pointer for this window, its drawer whatever its
  // size, and drops the grab on a click elsewhere. Not while a panel the
  // mode opened has the keys, nor during a hand-off.
  // The compositor clears a grab that starts before the window has the
  // keyboard, so it starts once the bar has it, and a moment's loss while
  // the focus is primed does not drop it.
  property bool keysGrabReady: false
  onKeysWindowActiveChanged: if (keysHere && keysWindowActive) keysGrabReady = true
  HyprlandFocusGrab {
    id: keysGrab
    active: barWindow.keysHere && barWindow.keysGrabReady
    windows: [barWindow]
    // Only the compositor's clear ends the mode: the grab also clears when
    // the mode lets go of the keys.
    // Not while the bar remaps (a blur change, a screen move): the unmap
    // clears the grab, and the mode goes on once the bar maps again.
    onCleared: if (barWindow.keysHere && !barWindow.remapping) root.barKeys.leave()
  }
  HyprlandFocusGrab {
    // Hover drawers must stay passive so wheel input reaches other windows.
    // Only an explicitly opened keyboard drawer needs outside-click dismissal.
    active: drawer.opened && drawer.keyboardMode && drawer.grabReady && !root.activePopout && !barWindow.keysHere
    windows: [barWindow]
    // A drawer already closed (its timer, Esc) has nothing left to close.
    onCleared: if (drawer.opened) drawer.close("outside")
  }
  ManagedDrawer {
    id: drawer
    bar: root
    hostWindow: barWindow
    onPinnedTimeout: if (barWindow.drawerKeys) { focusBack.address = barWindow.keysTakenFrom; focusBack.restart() }
    onOpenedChanged: if (!opened) barWindow.keysTakenFrom = ""
  }
  // A group's submenu beside its row in a zone's menu (On demand "menu").
  ManagedDrawer { id: submenu; bar: root; hostWindow: barWindow; parentMenu: drawer }
  // On the notch the camera alone reveals the bar.
  Item {
    id: autoHideStrip
    visible: barWindow.autoHideActive
    x: barWindow.notchLook ? barWindow.notchLeft : root.position === "right" ? barWindow.width - width : 0
    y: root.position === "bottom" ? barWindow.height - height : 0
    width: !visible ? 0 : barWindow.notchLook ? barWindow.notchRight - barWindow.notchLeft
      : root.vertical ? barWindow.autoHideEdge : barWindow.width
    height: !visible ? 0 : barWindow.notchLook ? barWindow.notch.height
      : root.vertical ? barWindow.height : barWindow.autoHideEdge
    HoverHandler { id: edgeHover }
  }
  EffectSurface {
    id: mainStrip
    x: root.position === "right" ? barWindow.drawerExtent + barWindow.autoHideOffset
      : root.position === "left" ? -barWindow.autoHideOffset : 0
    y: root.position === "bottom" ? barWindow.drawerExtent + barWindow.autoHideOffset
      : root.position === "top" ? -barWindow.autoHideOffset : 0
    width: root.vertical ? barWindow.extent : barWindow.width
    height: root.vertical ? barWindow.height : barWindow.extent
    // A flat bar is this strip itself, square and edge to edge like
    // Omarchy's bar; the other styles draw their surfaces inside it.
    color: root.flat && !barWindow.notchLook ? root.mainSurfaceColor : "transparent"
    shadowEnabled: root.flat && root.surfaceEffects.shadow
    shadowSize: root.surfaceEffects.shadowSize
    shadowOpacity: root.surfaceEffects.shadowOpacity
    radius: 0
    borderSpec: Border.none()
    ThemeEdge { visible: root.flat && !barWindow.notchLook }
  }
  // A floating bar: one continuous surface, held off the edges like islands.
  EffectSurface {
    id: floatSurface
    visible: root.floating && !barWindow.notchLook && !barWindow.notchWrap
    x: mainStrip.x + (root.vertical ? (barWindow.extent - barWindow.barSize) / 2 : root.edgeGap)
    y: mainStrip.y + (root.vertical ? root.edgeGap : (barWindow.extent - barWindow.barSize) / 2)
    width: root.vertical ? barWindow.barSize : mainStrip.width - root.edgeGap * 2
    height: root.vertical ? mainStrip.height - root.edgeGap * 2 : barWindow.barSize
    color: root.mainSurfaceColor
    shadowEnabled: root.surfaceEffects.shadow
    shadowSize: root.surfaceEffects.shadowSize
    shadowOpacity: root.surfaceEffects.shadowOpacity
    radius: root.islandRounding
    // A side bar's top corner on the screen's edge follows the screen's
    // rounded corner (LOOK-149).
    topLeftRadius: barWindow.shelfSquares(floatSurface, "tl") ? 0
      : barWindow.outerCorners && root.position === "left" ? barWindow.outerCorners.top : undefined
    topRightRadius: barWindow.shelfSquares(floatSurface, "tr") ? 0
      : barWindow.outerCorners && root.position === "right" ? barWindow.outerCorners.top : undefined
    // Square where a shelf joins flush or runs past the end (DEMAND-122).
    bottomLeftRadius: barWindow.shelfSquares(floatSurface, "bl") ? 0 : undefined
    bottomRightRadius: barWindow.shelfSquares(floatSurface, "br") ? 0 : undefined
    borderSpec: root.islandBorder
    ThemeEdge { edge: false; inset: Border.top(floatSurface.borderSpec); radius: Math.max(0, floatSurface.radius - inset) }
  }
  // On the notched screen it dips round the camera and follows the
  // screen's top corners, a gap off both (LOOK-147).
  NotchWrapSurface {
    id: wrapSurface
    visible: root.floating && barWindow.notchWrap
    x: mainStrip.x + root.edgeGap
    y: mainStrip.y + (barWindow.extent - barWindow.barSize) / 2
    width: mainStrip.width - root.edgeGap * 2
    height: barWindow.barSize
    color: root.mainSurfaceColor
    shadowEnabled: root.surfaceEffects.shadow
    shadowSize: root.surfaceEffects.shadowSize
    shadowOpacity: root.surfaceEffects.shadowOpacity
    borderSpec: root.islandBorder
    topRadius: barWindow.outerCorners ? barWindow.outerCorners.top : root.islandRounding
    bottomRadius: root.islandRounding
    bottomLeftRadius: barWindow.shelfSquares(wrapSurface, "bl") ? 0 : root.islandRounding
    bottomRightRadius: barWindow.shelfSquares(wrapSurface, "br") ? 0 : root.islandRounding
    cut: visible ? NotchModel.wrapCut(barWindow.notch, barWindow.width, x - mainStrip.x, y - mainStrip.y, root.edgeGap) : null
  }
  // The camera's own black, so the zones meet it however wide it really is,
  // in the housing's shape. Zones as tall as it cover its corners as they
  // come out (notchTuck).
  NotchShape {
    id: cameraShape
    visible: barWindow.notchLook
    x: mainStrip.x + barWindow.notchLeft
    y: mainStrip.y
    width: barWindow.notchRight - barWindow.notchLeft
    height: barWindow.notch ? barWindow.notch.height : 0
    notch: barWindow.notch
    shadowEnabled: root.surfaceEffects.shadow
    shadowSize: root.surfaceEffects.shadowSize
    shadowOpacity: root.surfaceEffects.shadowOpacity
  }
  Loader {
    x: mainStrip.x
    y: mainStrip.y
    width: mainStrip.width
    // On the notch: the bar's row and room for a zone's second (zoneWrap).
    height: barWindow.notchLook ? root.barSize * 2 : mainStrip.height
    transformOrigin: Item.TopLeft
    sourceComponent: barContents

    // A child of the loader, not a sibling of the sections: an ancestor stays
    // hovered while the pointer is over a widget.
    HoverHandler {
      onHoveredChanged: root.setBarHovered(hovered)
      Component.onDestruction: if (hovered) root.setBarHovered(false)
    }
    HoverHandler { id: windowHover }
  }
  // The pointer anywhere on this window, the drawer included: it ends only
  // when the window loses the pointer (DRAG-77).
  HoverHandler { onHoveredChanged: if (!hovered && root.barDragWindow === barWindow) dragRelease.pointerLeft() }
  // Activity badges (PeekBadge): over the strip, so one stays in sight
  // while the strip slides out under it. On the notch, one each side of
  // the camera.
  Repeater {
    model: barWindow.notchLook ? null : peekOrder
    PeekBadge {
      required property string key
      window: barWindow
      target: barWindow.peekItems[key] || null
      out: barWindow.badgesOut
    }
  }
  PeekBadge {
    window: barWindow
    target: barWindow.notchLook ? barWindow.peekLeft : null
    side: "left"
    out: barWindow.badgesOut && !!target
  }
  PeekBadge {
    window: barWindow
    target: barWindow.notchLook ? barWindow.peekRight : null
    side: "right"
    out: barWindow.badgesOut && !!target
  }
  // The pointer over this window's bar, for areas that must know where it
  // is whatever widget sits on top (the centre's hover reveal).
  readonly property var barPointer: windowHover

  // The keyboard mode's keys (BarKeys.qml); a key let go unfolds a group
  // under the cursor, so a held key sweeping past never flashes one.
  readonly property Item keyCatcher: keyCatcherItem
  property Item prefsButton: null
  Item {
    id: keyCatcherItem
    Keys.onPressed: function(event) {
      if (event.key === Qt.Key_Escape && root.cancelIconDrag()) event.accepted = true
      else if (root.barKeys.barKey(event)) event.accepted = true
    }
    Keys.onReleased: function(event) { if (!event.isAutoRepeat) root.barKeys.released() }
    // The mode's keys are its own: a widget's window-wide Shortcut (Plume's
    // Esc for its settings) would otherwise take them first in this window.
    Keys.onShortcutOverride: function(event) { if (root.barKeys.here) event.accepted = true }
  }

  Item {
    x: mainStrip.x; y: mainStrip.y
    width: mainStrip.width; height: mainStrip.height
    Repeater {
      model: SectionsModel.zones
      Item {
        id: zoneTarget
        required property string modelData
        required property int index
        x: root.vertical ? 0 : index * parent.width / 3
        y: root.vertical ? index * parent.height / 3 : 0
        width: root.vertical ? parent.width : parent.width / 3
        height: root.vertical ? parent.height / 3 : parent.height
        readonly property var members: root.managedSlots(modelData, barWindow)
        WidgetButton {
          bar: root
          // The zone's circle (ZoneDot) instead of a glyph.
          hasVisualContent: true
          tooltipText: ({ left: "Left", center: "Center", right: "Right" })[zoneTarget.modelData] + " drawer"
          // This window's own slots, not every monitor's: read per frame
          // while widths animate.
          visible: !root.onDemandDots && zoneTarget.members.length > 0 && !barWindow.moduleItems.some(function(slot) {
            return slot && slot.region === zoneTarget.modelData && slot.mainVisible && slot.width > 0 && root.sameWindow(root.targetWindow(slot), barWindow)
          })
          anchors.centerIn: parent
          width: root.barSize; height: root.barSize
          // A click pins the drawer (DEMAND-104).
          onPressed: drawer.openZone(zoneTarget.modelData, true, "", null, null, true)
          HoverHandler {
            id: zoneHover
            enabled: parent.visible && !root.barHidden && !preferencesPane.opened
            onHoveredChanged: {
              if (hovered) drawer.sourceEnter(zoneTarget.modelData, function() { return zoneHover.hovered })
              else drawer.sourceLeave(zoneTarget.modelData)
            }
          }
          HoverHighlight {
            anchors.fill: parent
            anchors.margins: root.highlightInset(parent.height)
            z: -1
            hovered: zoneHover.hovered && !root.barDragSource
            motionEnabled: root.animationsEnabled
            hoverColor: root.onBarHoverColor
            selectedColor: root.onBarSelectedColor
            rounding: barWindow.metrics.highlightRadius
            cornerHost: barWindow
          }
          ZoneDot { ink: root.barForeground }
        }
      }
    }
  }

  // The keyboard mode's key strip (docs/behavior/keyboard.md): at the far edge from
  // the bar (along the bottom for a side bar), so panels and drawers that
  // open beside the bar are never under it. It shows this edge's keys, the
  // search while finding, and every shortcut on ?.
  // Its surface is mapped once and stays, transparent and taking no input
  // while the strip is not shown (BarKeysModel.keyStrip): mapping it made
  // the frame the keys came on a long one. At rest it holds the bar's keys,
  // so the keys coming on neither maps nor resizes it.
  PanelWindow {
    id: keysStrip
    readonly property var keys: root.barKeys
    readonly property bool wanted: keys.heldBy(barWindow) && !keys.suspended && (root.keyLegend || keys.searching || keys.sheet)
    // The bar's own surface names, so its blur rule covers the legend too.
    readonly property string layer: root.overlayStyled.surface && root.surfaceEffects.blur ? "powerbar" : "powerbar-keys"
    property string mappedLayer: ""
    readonly property var surface: KeysModel.keyStrip(wanted, barWindow.sliding, layer, mappedLayer)
    Component.onCompleted: mappedLayer = layer
    onVisibleChanged: if (visible) mappedLayer = layer; else keysStripRemap.restart()
    screen: barWindow.screen
    visible: surface.mapped
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: layer
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region {}
    anchors.bottom: root.position !== "bottom"
    anchors.top: root.position === "bottom"
    margins.bottom: root.position !== "bottom" ? Style.space(24) : 0
    margins.top: root.position === "bottom" ? Style.space(24) : 0
    implicitWidth: Math.ceil(stripCard.implicitWidth) + 2 * root.overlayShadowPad
    implicitHeight: Math.ceil(stripCard.implicitHeight) + 2 * root.overlayShadowPad
    // Its text: the bar's once the legend is drawn like the bar.
    readonly property color ink: root.overlayStyled.surface ? root.barForeground : Commons.Color.popups.text
    readonly property var entries: KeysModel.legend(root.position, keys.mode, !!keys.drawer && !keys.drawer.namedMenu)
    readonly property var sheetEntries: wanted && keys.sheet ? keys.sheetEntries() : []
    readonly property var sheetKeys: wanted && keys.sheet ? KeysModel.sheetKeys(root.position) : []
    EffectSurface {
      id: stripCard
      anchors.centerIn: parent
      // Hidden by its opacity, not visibility: a hidden column lays out
      // nothing, and the surface would shrink to its padding and grow again.
      // It fades as the compositor fades layers, with the user's tuning;
      // the README's no_anim rule for `powerbar` gives that one no fade.
      opacity: keysStrip.surface.shown ? 1 : 0
      Behavior on opacity {
        id: stripFade
        readonly property var fade: targetValue > 0.5 ? root.keyStripFadeIn : root.keyStripFadeOut
        enabled: root.systemMotion && keysStrip.layer !== "powerbar" && fade.ms > 0
        NumberAnimation { duration: stripFade.fade.ms; easing.type: Easing.BezierSpline; easing.bezierCurve: stripFade.fade.curve }
      }
      width: implicitWidth
      height: implicitHeight
      implicitWidth: stripColumn.implicitWidth + Style.space(24)
      implicitHeight: stripColumn.implicitHeight + Style.space(16)
      radius: root.overlayStyled.shape ? root.islandRounding : Style.cornerRadius
      color: root.overlayStyled.surface ? root.overlaySurfaceColor : Qt.alpha(Commons.Color.popups.background, 0.84)
      borderSpec: root.overlayStyled.shape ? root.islandBorder : Border.surfaceSpec("popups", "border", Commons.Color.popups.border, 1)
      shadowEnabled: root.overlayShadow
      shadowSize: root.surfaceEffects.shadowSize
      shadowOpacity: root.surfaceEffects.shadowOpacity
      Column {
        id: stripColumn
        anchors.centerIn: parent
        spacing: Style.space(10)
        // ?: the mode's keys on the left, every widget's and group's own
        // shortcut on this bar on the right (KEYS-70).
        Row {
          visible: keysStrip.keys.sheet
          spacing: Style.space(20)
          Column {
            spacing: Style.space(6)
            Text {
              textFormat: Text.PlainText
              text: "Keyboard mode"
              color: keysStrip.ink
              font.family: Style.font.family
              font.pixelSize: Style.font.bodySmall
              font.bold: true
            }
            Grid {
              columns: 2
              columnSpacing: Style.space(12)
              rowSpacing: Style.space(4)
              Repeater {
                model: keysStrip.sheetKeys.length * 2
                Item {
                  required property int index
                  readonly property var entry: keysStrip.sheetKeys[Math.floor(index / 2)]
                  implicitWidth: index % 2 ? keyLabel.implicitWidth : keyCaps.implicitWidth
                  implicitHeight: Math.max(keyCaps.implicitHeight, keyLabel.implicitHeight)
                  Row {
                    id: keyCaps
                    visible: index % 2 === 0
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Style.space(4)
                    Repeater {
                      model: entry ? String(entry.keys).split(" ") : []
                      KeyBadge { required property var modelData; text: modelData; foreground: keysStrip.ink }
                    }
                  }
                  Text {
                    textFormat: Text.PlainText
                    id: keyLabel
                    visible: index % 2 === 1
                    anchors.verticalCenter: parent.verticalCenter
                    text: entry ? entry.label : ""
                    color: Qt.alpha(keysStrip.ink, 0.7)
                    font.family: Style.font.family
                    font.pixelSize: Style.font.bodySmall
                  }
                }
              }
            }
          }
          Rectangle {
            width: 1
            height: parent.height
            color: Qt.alpha(keysStrip.ink, 0.14)
          }
          Column {
            spacing: Style.space(6)
            Text {
              textFormat: Text.PlainText
              text: "Widgets and groups"
              color: keysStrip.ink
              font.family: Style.font.family
              font.pixelSize: Style.font.bodySmall
              font.bold: true
            }
            Text {
              textFormat: Text.PlainText
              visible: keysStrip.sheetEntries.length === 0
              width: Style.space(220)
              wrapMode: Text.WordWrap
              text: "No widget on this bar has a shortcut yet. Set them in Preferences → Layout."
              color: Qt.alpha(keysStrip.ink, 0.7)
              font.family: Style.font.family
              font.pixelSize: Style.font.bodySmall
            }
            Grid {
              columns: 2
              columnSpacing: Style.space(16)
              rowSpacing: Style.space(4)
              Repeater {
                model: keysStrip.sheetEntries.length * 2
                Item {
                  required property int index
                  readonly property var entry: keysStrip.sheetEntries[Math.floor(index / 2)]
                  implicitWidth: index % 2 ? sheetCombo.implicitWidth : sheetName.implicitWidth
                  implicitHeight: Math.max(sheetCombo.implicitHeight, sheetName.implicitHeight)
                  Text {
                    textFormat: Text.PlainText
                    id: sheetName
                    visible: index % 2 === 0
                    anchors.verticalCenter: parent.verticalCenter
                    text: entry ? entry.name : ""
                    color: Qt.alpha(keysStrip.ink, 0.7)
                    font.family: Style.font.family
                    font.pixelSize: Style.font.bodySmall
                  }
                  KeyCombo {
                    id: sheetCombo
                    visible: index % 2 === 1
                    anchors.verticalCenter: parent.verticalCenter
                    keys: entry ? entry.keys : []
                    foreground: keysStrip.ink
                  }
                }
              }
            }
          }
        }
        // /: what is typed, and whether anything matches.
        Row {
          visible: keysStrip.keys.searching
          spacing: Style.space(8)
          Text {
            textFormat: Text.PlainText
            text: "Find"
            color: Qt.alpha(keysStrip.ink, 0.7)
            font.family: Style.font.family
            font.pixelSize: Style.font.bodySmall
            anchors.verticalCenter: parent.verticalCenter
          }
          BorderSurface {
            width: Math.max(Style.space(140), queryText.implicitWidth + Style.space(16))
            height: queryText.implicitHeight + Style.space(8)
            // Nested inside the card: its radius less the card's inset.
            radius: Math.max(2, Math.min(stripCard.radius - Style.space(8), Style.space(6)))
            color: Qt.alpha(keysStrip.ink, 0.06)
            borderSpec: Border.flat(Commons.Color.accent, 1)
            Text {
              textFormat: Text.PlainText
              id: queryText
              x: Style.space(8)
              anchors.verticalCenter: parent.verticalCenter
              text: keysStrip.keys.query + "▏"
              color: keysStrip.ink
              font.family: Style.font.family
              font.pixelSize: Style.font.body
            }
          }
          Text {
            textFormat: Text.PlainText
            readonly property bool none: keysStrip.keys.query !== "" && keysStrip.keys.matchCount === 0
            text: keysStrip.keys.query === "" ? "Type part of a name" : none ? "No widget named that"
              : keysStrip.keys.matchCount === 1 ? "1 match" : (keysStrip.keys.matchIndex + 1) + " of " + keysStrip.keys.matchCount
            color: none ? Commons.Color.urgent : Qt.alpha(keysStrip.ink, 0.7)
            font.family: Style.font.family
            font.pixelSize: Style.font.bodySmall
            anchors.verticalCenter: parent.verticalCenter
          }
        }
        // The keys for where the cursor is; the sheet already lists them all.
        Row {
          visible: !keysStrip.keys.sheet
          spacing: Style.space(14)
          Repeater {
            model: keysStrip.entries
            Row {
              required property var modelData
              spacing: Style.space(5)
              Repeater {
                model: String(modelData.keys).split(" ")
                KeyBadge { required property var modelData; text: modelData; anchors.verticalCenter: parent.verticalCenter }
              }
              Text {
                textFormat: Text.PlainText
                text: modelData.label
                color: Qt.alpha(keysStrip.ink, 0.75)
                font.family: Style.font.family
                font.pixelSize: Style.font.bodySmall
                anchors.verticalCenter: parent.verticalCenter
              }
            }
          }
        }
      }
    }
  }

  // A strip that let go of its surface to take a new namespace maps again.
  Timer { id: keysStripRemap; interval: 60; onTriggered: keysStrip.mappedLayer = keysStrip.layer }

  PopupWindow {
    id: tooltipWindow
    // Never takes the pointer: a tooltip that slid over its widget or the
    // drawer would steal the hover that keeps it shown.
    mask: Region {}

    readonly property bool cardUp: root.tooltipShown && root.tooltipTarget !== null && root.tooltipText !== "" && root.targetBelongsToWindow(root.tooltipTarget, barWindow)
    // The surface stays mapped, empty, while no card is up (LOOK-153).
    // Mapped fresh under a still pointer, Hyprland handed it the pointer
    // in spite of its empty mask until the pointer moved, so the bar read
    // unhovered and the card closed 80 ms after it showed. Nor does the
    // compositor fade an old card out beside a new one, and nothing maps
    // while the bar slides. It waits for its own length, not the bar's: a
    // bar mapped again (LOOK-127, LOOK-151) has no size until the
    // compositor's first configure, a popup asked for at no length is a
    // protocol error that ends the shell, and on a side bar a visible bound
    // to the bar's height ran before span did (LOOK-152). Only the length:
    // the reach depends on grown, which a visibility change resets.
    visible: (root.vertical ? implicitHeight : implicitWidth) > 0
    onCardUpChanged: {
      if (cardUp) Qt.callLater(barWindow.reanchorTooltip)
      else text = ""
    }
    color: "transparent"
    // One surface for every card: it spans the bar window's whole length,
    // pinned to one corner of it, reaches out from the bar as far as the
    // bubble needs, and the bubble moves inside it. Moving the popup
    // itself raced Qt: a popup that changes size is repositioned by Qt
    // from the anchor it was first shown at (Quickshell keeps its own
    // anchor apart), so a card resized for new text flashed back there for
    // a frame, doubled or cut, before Quickshell placed it again.
    readonly property bool far: root.position === "bottom" || root.position === "right"
    readonly property real span: root.alongSize(barWindow)
    // How far out from the bar's window edge the surface reaches: the room
    // the card's words need until it is first placed, then only more while
    // shown (onAnchoring), so neither a bubble moving nor shorter words (a
    // vertical bar's card is as wide as its words) resize it.
    readonly property real room: (root.vertical ? barWindow.width : barWindow.height) + Math.ceil(root.vertical ? tooltipBubble.implicitWidth : tooltipBubble.implicitHeight) + 2 * root.overlayShadowPad + 6
    property real grown: 0
    readonly property real reach: Math.ceil(grown > 0 ? grown : room)
    // The words shown, taken with the place: a card whose new target has
    // no place yet keeps its old words where it stands, never the new
    // name beside the old widget.
    property string text: ""
    onVisibleChanged: if (!visible) { grown = 0; text = "" }
    implicitWidth: root.vertical ? reach : span
    implicitHeight: root.vertical ? span : reach
    // The bubble's place in the bar window's coordinates, and the surface's
    // corner there.
    property point at: Qt.point(0, 0)
    readonly property real originX: root.position === "right" ? barWindow.width - reach : 0
    readonly property real originY: root.position === "bottom" ? barWindow.height - reach : 0

    anchor {
      id: tooltipAnchor
      window: barWindow
      adjustment: PopupAdjustment.None
      // The bar window's corner on the bar's own side: the surface grows
      // away from it and never moves.
      edges: (tooltipWindow.far && !root.vertical ? Edges.Bottom : Edges.Top) | (tooltipWindow.far && root.vertical ? Edges.Right : Edges.Left)
      gravity: (tooltipWindow.far && !root.vertical ? Edges.Top : Edges.Bottom) | (tooltipWindow.far && root.vertical ? Edges.Left : Edges.Right)
      rect.x: 0
      rect.y: 0
      rect.width: barWindow.width
      rect.height: barWindow.height

      // Out from the bar beside the target, never over an open drawer or
      // menu (TooltipModel).
      onAnchoring: {
        // Only for a card that is up: the surface stays mapped (LOOK-153),
        // so it is anchored again while a hovered widget's card still
        // waits its 400 ms too, and words set then were never cleared when
        // the pointer left before the card came up (LOOK-154).
        if (!tooltipWindow.cardUp) return
        var target = root.tooltipTarget
        if (!root.targetBelongsToWindow(target, barWindow)) return
        // A widget not laid out yet (a zone opening under the cursor) has
        // no place to show: the card waits where it is until it has one.
        if (!(target.width > 0) || !(target.height > 0)) return
        // One just grown from no width sits where its Grid has not placed
        // it yet (positioners lay out at the next polish): measured there,
        // the card stood for a frame at the zone's start.
        for (var p = target; p; p = p.parent) if (typeof p.forceLayout === "function") p.forceLayout()
        var box = barWindow.contentItem.mapFromItem(target, 0, 0, target.width, target.height)
        // A submenu's row: beside the submenu.
        var surface = submenu.opened && !submenu.steppedAside && root.itemWithin(target, submenu) ? submenu : drawer
        var open = surface.opened && !surface.steppedAside
        tooltipWindow.text = root.tooltipText
        var size = { width: Math.ceil(tooltipBubble.implicitWidth), height: Math.ceil(tooltipBubble.implicitHeight) }
        var at = TooltipModel.place(root.position, { x: box.x, y: box.y, width: box.width, height: box.height },
          size, 6,
          open ? { x: surface.x, y: surface.y, width: surface.width, height: surface.height, vertical: surface.stripVertical,
            before: surface === submenu && !!submenu.subPlace && submenu.subPlace.before } : barWindow.wrapRowNear(box),
          open && root.itemWithin(target, surface), { width: barWindow.width, height: barWindow.height },
          { x: mainStrip.x, y: mainStrip.y, width: mainStrip.width, height: mainStrip.height }, root.overlayShadowPad)
        var pad = root.overlayShadowPad
        var need = root.position === "top" ? at.y + size.height + pad
          : root.position === "bottom" ? barWindow.height - at.y + pad
          : root.position === "left" ? at.x + size.width + pad
          : barWindow.width - at.x + pad
        need = Math.max(need, tooltipWindow.room)
        if (need > tooltipWindow.grown) tooltipWindow.grown = need
        tooltipWindow.at = Qt.point(Math.round(at.x), Math.round(at.y))
      }
    }

    EffectSurface {
      id: tooltipBubble
      visible: tooltipWindow.cardUp && tooltipWindow.text !== "" && !barWindow.sliding
      x: tooltipWindow.at.x - tooltipWindow.originX
      y: tooltipWindow.at.y - tooltipWindow.originY
      width: implicitWidth
      height: implicitHeight
      implicitWidth: tooltipLabel.implicitWidth + 20
      implicitHeight: tooltipLabel.implicitHeight + 14
      color: root.overlayStyled.surface ? root.overlaySurfaceColor : Commons.Color.tooltip.background
      borderSpec: root.overlayStyled.shape ? root.islandBorder : Border.surfaceSpec("tooltip", "border", Commons.Color.tooltip.border, 1)
      // A pill at most, as drawers cap theirs.
      radius: root.overlayStyled.shape ? Math.min(root.islandRounding, implicitHeight / 2) : Style.cornerRadius
      shadowEnabled: root.overlayShadow
      shadowSize: root.surfaceEffects.shadowSize
      shadowOpacity: root.surfaceEffects.shadowOpacity

      Text {
        id: tooltipLabel
        textFormat: Text.PlainText
        anchors.centerIn: parent
        text: tooltipWindow.text
        color: root.overlayStyled.surface ? root.barForeground : Commons.Color.tooltip.text
        font.family: root.fontFamily
        font.pixelSize: Style.font.body
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
      }
    }
  }

  Component {
    id: barContents
    Item {
      anchors.fill: parent
      // Beneath every zone: it takes presses on the bar's empty space only.
      // Kept out of the centre's own item so the centre can be raised over
      // the other zones while it expands without covering their widgets.
      CenterGestureArea {
        anchors.fill: parent
        transform: Translate {
          x: barWindow.shiftX(barWindow.centerShift) + (root.vertical ? 0 : barWindow.fitShift)
          y: barWindow.shiftY(barWindow.centerShift) + (root.vertical ? barWindow.fitShift : 0)
        }
      }
      CenterModules {
        anchors.fill: parent
        homeWindow: barWindow
        leftEnd: leftIsland.visible ? leftIsland.x + leftIsland.width : barWindow.metrics.screenInset
        rightStart: rightIsland.visible ? rightIsland.x : barWindow.width - barWindow.metrics.screenInset
        // An expanding zone lies over the zones it hides or yields, so the
        // pointer reaches its widgets first (Qt still hovers disabled items).
        z: barWindow.inlineZoneName === "center" ? 1 : 0
        transform: Translate {
          x: barWindow.shiftX(barWindow.centerShift) + (root.vertical ? 0 : barWindow.fitShift)
          y: barWindow.shiftY(barWindow.centerShift) + (root.vertical ? barWindow.fitShift : 0)
        }
      }
      // Each side's island, highlights and widgets in one layer. On the notch
      // with autohide (or switched off) it clips at the camera's middle, so a zone sliding in
      // vanishes under it rather than coming out the other side.
      ZoneClip {
        id: leftZone
        z: barWindow.inlineZoneName === "left" ? 1 : 0
        clipping: barWindow.notchLook && barWindow.stripAway
        clipTo: barWindow.notchLeft + barWindow.notchTuck
        rowHeight: barWindow.notchLook ? root.barSize : 0
        // Past the screen edge the zone's outer widgets hang in a second row.
        readonly property var wrap: barWindow.notchLook ? root.zoneWrap(leftModules, null, "left", barWindow.width) : null
        onWrapChanged: root.applyWrap(leftModules, null, wrap, leftHanger, "left", barWindow.width)
        NotchHanger {
          id: leftHanger
          bar: root
          side: "left"
          wrap: leftZone.wrap
          width: parent.width
          height: root.barSize * 2
          inner: barWindow.notchLeft + barWindow.notchTuck
          shadowEnabled: root.surfaceEffects.shadow
          shadowSize: root.surfaceEffects.shadowSize
          shadowOpacity: root.surfaceEffects.shadowOpacity
          rowEnd: wrap ? wrap.row[1] + barWindow.metrics.endPad(wrap.spill.last) : 0
          color: root.mainSurfaceColor
          transform: Translate { x: barWindow.slideX("left", barWindow.leftShift) }
        }
        IslandSurface {
          id: leftIsland
          zoneHidden: barWindow.zoneHidden("left")
          notchSide: barWindow.notchLook ? "left" : ""
          transform: Translate { x: barWindow.slideX("left", barWindow.leftShift); y: barWindow.slideY("left", barWindow.leftShift) }
          // The screen's rounded corner above it (LOOK-148), or beside it on
          // a side bar, where this island is the top one (LOOK-149).
          topLeftRadius: barWindow.shelfSquares(leftIsland, "tl") ? 0
            : barWindow.outerCorners && root.position !== "right" ? barWindow.outerCorners.top : undefined
          topRightRadius: barWindow.shelfSquares(leftIsland, "tr") ? 0
            : barWindow.outerCorners && root.position === "right" ? barWindow.outerCorners.top : undefined
          x: root.vertical ? (parent.width - width) / 2 : leftModules.x + leftModules.shownLead - barWindow.metrics.endPad(leftModules.leadSpill)
          y: root.vertical ? leftModules.y + leftModules.shownLead - barWindow.metrics.endPad(leftModules.leadSpill) : (parent.height - height) / 2
          width: root.vertical ? root.barSize : leftModules.width - leftModules.shownLead - leftModules.shownTrail + barWindow.metrics.endPad(leftModules.leadSpill) + barWindow.metrics.endPad(leftModules.trailSpill)
            + (barWindow.notchLook ? barWindow.metrics.screenInset + barWindow.notchTuck : 0)
          height: root.vertical ? leftModules.height - leftModules.shownLead - leftModules.shownTrail + barWindow.metrics.endPad(leftModules.leadSpill) + barWindow.metrics.endPad(leftModules.trailSpill) : barWindow.barSize
          visible: root.islands && leftModules.shownLength > 0 && opacity > 0 && !leftHanger.shown
        }
        HighlightLayer { zone: "left"; island: leftIsland; transform: Translate { x: barWindow.slideX("left", barWindow.leftShift); y: barWindow.slideY("left", barWindow.leftShift) } }
        LeftModules {
          id: leftModules
          homeWindow: barWindow
          z: barWindow.inlineZoneName === "left" ? 1 : 0
          transform: Translate { x: barWindow.slideX("left", barWindow.leftShift); y: barWindow.slideY("left", barWindow.leftShift) }
          // Positioned with x/y, never with anchors switched by orientation: a
          // switch passes through a state anchored both ways, and Qt then writes
          // width/height directly, which removes their bindings for good.
          // On the notch its end meets the camera, one screen inset away.
          x: root.vertical ? (parent.width - width) / 2
            : barWindow.notchLook ? barWindow.notchLeft - barWindow.metrics.screenInset - width + shownTrail - barWindow.metrics.endPad(trailSpill)
            : barWindow.metrics.screenInset + barWindow.metrics.endPad(leadSpill)
          y: root.vertical ? barWindow.metrics.screenInset + barWindow.metrics.endPad(leadSpill) : (parent.height - height) / 2
        }
        Binding { target: barWindow; property: "leftReach"; value: barWindow.notchLook ? barWindow.notchLeft + barWindow.notchTuck - leftIsland.x : 0 }
        Binding { target: barWindow; property: "leftRow"; value: leftHanger.shown ? leftHanger.reach : 0 }
      }
      ZoneClip {
        id: rightZone
        z: barWindow.inlineZoneName === "right" ? 1 : 0
        clipping: barWindow.notchLook && barWindow.stripAway
        clipFrom: barWindow.notchRight - barWindow.notchTuck
        clipTo: barWindow.width
        rowHeight: barWindow.notchLook ? root.barSize : 0
        readonly property var wrap: barWindow.notchLook ? root.zoneWrap(rightModules, preferencesButton, "right", barWindow.width) : null
        onWrapChanged: root.applyWrap(rightModules, preferencesButton, wrap, rightHanger, "right", barWindow.width)
        NotchHanger {
          id: rightHanger
          bar: root
          side: "right"
          wrap: rightZone.wrap
          width: parent.width
          height: root.barSize * 2
          inner: barWindow.notchRight - barWindow.notchTuck
          shadowEnabled: root.surfaceEffects.shadow
          shadowSize: root.surfaceEffects.shadowSize
          shadowOpacity: root.surfaceEffects.shadowOpacity
          rowEnd: wrap ? wrap.row[0] - barWindow.metrics.endPad(wrap.spill.first) : 0
          color: root.mainSurfaceColor
          transform: Translate { x: barWindow.slideX("right", barWindow.rightShift) }
        }
        IslandSurface {
          id: rightIsland
          visible: (root.islands || notchSide !== "") && opacity > 0 && !rightHanger.shown
          zoneHidden: barWindow.zoneHidden("right")
          notchSide: barWindow.notchLook ? "right" : ""
          transform: Translate { x: barWindow.slideX("right", barWindow.rightShift); y: barWindow.slideY("right", barWindow.rightShift) }
          topRightRadius: barWindow.shelfSquares(rightIsland, "tr") ? 0
            : barWindow.outerCorners && !root.vertical ? barWindow.outerCorners.top : undefined
          readonly property real start: barWindow.notchLook ? barWindow.notchRight - barWindow.notchTuck
            : rightModules.shownLength > 0
            ? root.along(rightModules) + rightModules.shownLead - barWindow.metrics.endPad(rightModules.leadSpill)
            : root.along(preferencesButton) - barWindow.metrics.endPad(preferencesButton.cellSpill)
          x: root.vertical ? (parent.width - width) / 2 : start
          y: root.vertical ? start : (parent.height - height) / 2
          // Measured from start, never from x or y: on a vertical bar x depends on
          // width, so width depending on x would loop when the orientation flips.
          width: root.vertical ? root.barSize : preferencesButton.x + preferencesButton.width + barWindow.metrics.endPad(preferencesButton.cellSpill) - start
          height: root.vertical ? preferencesButton.y + preferencesButton.height + barWindow.metrics.endPad(preferencesButton.cellSpill) - start : barWindow.barSize
        }
        HighlightLayer { zone: "right"; island: rightIsland; transform: Translate { x: barWindow.slideX("right", barWindow.rightShift); y: barWindow.slideY("right", barWindow.rightShift) } }
        PreferencesButton {
          id: preferencesButton
          zoneHidden: barWindow.zoneHidden("right")
          // The keyboard mode's last stop on the bar.
          Component.onCompleted: barWindow.prefsButton = preferencesButton
          Component.onDestruction: if (barWindow.prefsButton === preferencesButton) barWindow.prefsButton = null
          transform: [
            Translate { x: barWindow.slideX("right", barWindow.rightShift); y: barWindow.slideY("right", barWindow.rightShift) },
            Translate { x: preferencesButton.wrapX; y: preferencesButton.wrapY }
          ]
          // On the notch the right zone runs out from the camera and the
          // button ends it, never further than its corner at the screen edge
          // (the widgets past it wrap; zoneWrap).
          x: root.vertical ? (parent.width - width) / 2
            : barWindow.notchLook ? (rightModules.shownLength > 0 ? Math.min(rightModules.x + rightModules.width, root.pinnedTrailX(preferencesButton, parent.width))
              : barWindow.notchRight + barWindow.metrics.screenInset + barWindow.metrics.endPad(cellSpill))
            : parent.width - barWindow.metrics.screenInset - barWindow.metrics.endPad(cellSpill) - width
          y: root.vertical ? parent.height - barWindow.metrics.screenInset - barWindow.metrics.endPad(cellSpill) - height : (parent.height - height) / 2
        }
        RightModules {
          id: rightModules
          homeWindow: barWindow
          z: barWindow.inlineZoneName === "right" ? 1 : 0
          transform: Translate { x: barWindow.slideX("right", barWindow.rightShift); y: barWindow.slideY("right", barWindow.rightShift) }
          x: root.vertical ? (parent.width - width) / 2
            : barWindow.notchLook ? barWindow.notchRight + barWindow.metrics.screenInset - shownLead + barWindow.metrics.endPad(leadSpill)
            : preferencesButton.x - width
          y: root.vertical ? preferencesButton.y - height : (parent.height - height) / 2
        }
        Binding { target: barWindow; property: "rightReach"; value: barWindow.notchLook ? rightIsland.width : 0 }
        Binding { target: barWindow; property: "rightRow"; value: rightHanger.shown ? rightHanger.reach : 0 }
      }
    }
  }
}
