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
import "PreferencesModel.js" as PreferencesModel
import "ManagedModel.js" as ManagedModel
import "GroupsModel.js" as GroupsModel
import "GroupBadgeModel.js" as GroupBadgeModel
import "DragModel.js" as DragModel
import "HighlightModel.js" as HighlightModel
import "CellModel.js" as CellModel
import "PresenceModel.js" as PresenceModel
import "RenderModel.js" as RenderModel
import "SectionsModel.js" as SectionsModel
import "MotionModel.js" as MotionModel

AnimatedSlot {
  id: slot

  required property var record
  // On the notch it never wraps (zoneWrap pins it at the screen edge), so
  // these stay at rest; widgets carry the same state when they hang in
  // their zone's second row.
  property bool wrapped: false
  property real wrapShift: 0
  property real wrapAt: 0
  property Item wrapHanger: null
  readonly property real wrapX: wrapped ? wrapShift : 0
  readonly property real wrapY: wrapped ? root.barSize : 0
  readonly property bool wrapShown: !wrapped || !wrapHanger || wrapHanger.reach >= wrapAt - 0.5
  // With AnimatedSlot's own glide offset: transforms add up.
  transform: Translate { x: slot.wrapX; y: slot.wrapY }
  // Gone at once when it moves rows, then faded in as the black reaches it
  // (a Behavior's duration read through a binding raced the change).
  property real wrapOpacity: 1
  onWrapShownChanged: {
    wrapFade.stop()
    if (wrapShown && root.animationsEnabled) wrapFade.start()
    else wrapOpacity = wrapShown ? 1 : 0
  }
  NumberAnimation { id: wrapFade; target: slot; property: "wrapOpacity"; to: 1; duration: 90; easing.type: Easing.OutCubic }
  opacity: wrapOpacity
  readonly property bool powerbarRetainedSlot: true
  readonly property var entry: record.entry
  property var homeWindow: null
  readonly property string region: record.region
  // The list it is drawn in, and the one it is saved in: they differ only
  // for a widget of Omarchy's tray section, drawn beside the tray.
  readonly property string drawnList: record.drawn
  readonly property string savedList: record.list
  // The side of the centre's box it waits on, and so the dots it waits behind.
  readonly property string centerSide: SectionsModel.sideOf(drawnList, root.barOptions.centerSide, !!homeWindow && homeWindow.notchSplit) || "end"
  // The expansion that shows it in inline mode: its zone, the centre by side.
  readonly property string inlineToken: region === "center" ? "center:" + centerSide : region
  readonly property string moduleName: root.entryId(entry)
  readonly property var moduleSettings: root.entrySettings(entry)
  readonly property bool groupHeader: !!(entry && entry.powerbarGroupId)
  readonly property var groupConfig: groupHeader ? root.groupIndexes.byId[entry.powerbarGroupId] || null : null
  readonly property string customType: groupHeader ? "group" : root.customModuleType(entry)
  readonly property var registryMetadata: root.barWidgetRegistry.metadataFor(root.canonicalWidgetId(moduleName))
  readonly property bool firstParty: registryMetadata && registryMetadata.firstParty === true
  readonly property string pluginApiId: registered ? root.canonicalWidgetId(moduleName) : "bar-entry:" + moduleName
  // Re-evaluate when the registry mutates (Component reference changes,
  // plugin enabled/disabled, etc.). Reading the `widgets` property creates
  // the binding dependency — the wrapped function call alone wouldn't.
  readonly property var registryComponent: {
    var w = root.barWidgetRegistry.widgets
    if (customType) return null
    var registryName = root.canonicalWidgetId(moduleName)
    return repairItem.componentFor(registryName, w[registryName] ? w[registryName].component : null)
  }
  readonly property bool qmlCustom: customType === "qml"
  readonly property bool commandCustom: customType === "command"
  readonly property bool trayCustom: customType === "trayItem"
  readonly property bool registered: registryComponent !== null
  readonly property var activeItem: {
    if (registered) return registryLoader.item
    if (qmlCustom) return qmlLoader.item
    return componentLoader.item
  }
  readonly property bool hovered: drawerHost ? moduleHover.hovered : slotHover.hovered
  readonly property bool dragSource: root.barDragSource === slot
  // The released image is still gliding into this slot.
  readonly property bool settleHidden: root.slotSettleHidden(slot)
  readonly property bool panelOpen: root.activePopout === slot.activeItem
  readonly property bool drawerOpen: groupHeader && !!root.managedOwner && root.managedOwner.opened
    && root.managedOwner.groupId === entry.powerbarGroupId && root.managedOwner.anchorSlot === slot
  readonly property string instanceKey: record.key
  readonly property var preview: DragModel.slot(root.dragPreview, instanceKey, "bar:" + region)
  readonly property var memberGroup: groupHeader ? null : root.groupFor(instanceKey)
  readonly property var badgeInfo: memberGroup && memberGroup.badge ? GroupBadgeModel.sample(activeItem,
    entry && entry.powerbarBadgeProperty || "", entry && entry.powerbarUrgentProperty || "") : ({ count: 0, urgent: false })
  readonly property string visibilityMode: ManagedModel.mode(entry, registryMetadata || (customType ? { firstParty: false } : null), root.legacyVisibility)
  readonly property bool managed: visibilityMode === "managed"
  readonly property bool alwaysShown: visibilityMode === "shown"
  property var slotTargets: []
  property var drawerHost: null
  property alias presentationItem: presentation
  property alias highlightItem: barHighlight
  property bool activityVisible: false
  property real activityUntil: 0
  // Shown in the bar by an inline expansion of its zone.
  readonly property bool inlineShown: managed && !!homeWindow && homeWindow.inlineZone !== "" && homeWindow.inlineZone === inlineToken
    && !homeWindow.inlineShelf[instanceKey]
  // What it asks of its zone before the zone fit, and where it is after
  // it (PresenceModel.js).
  readonly property string claim: PresenceModel.claim(slot)
  readonly property bool fitFolded: !!(homeWindow && homeWindow.zoneFitFolded[instanceKey])
  readonly property bool fitYielded: !!(homeWindow && homeWindow.zoneFitYielded[instanceKey])
  readonly property bool fitOwn: !!(homeWindow && homeWindow.zoneFitOwn[instanceKey])
  readonly property string presence: PresenceModel.presence(slot)
  readonly property bool mainVisible: presence === "bar"
  // Fades only for zone-fit changes: a yield or fold fades the widget out
  // fast; a yielded widget comes back after the moment's zone has shrunk.
  // The flag stays up while yielded or folded, so the return fades too.
  property bool fitMotion: false
  onFitYieldedChanged: { fitMotion = true; fitMotionEnd.restart() }
  onFitFoldedChanged: { fitMotion = true; fitMotionEnd.restart() }
  Timer { id: fitMotionEnd; interval: 400; onTriggered: if (!slot.fitYielded && !slot.fitFolded) slot.fitMotion = false }
  readonly property var activityTargets: {
    var result = root.targetsForSlot(slot).slice()
    if (activeItem && result.indexOf(activeItem) < 0) result.unshift(activeItem)
    return result
  }
  function syncActivity() {
    activityExpiry.stop()
    var remaining = ManagedModel.remaining(activityUntil, Date.now())
    activityVisible = managed && remaining > 0
    if (activityVisible) { activityExpiry.interval = Math.max(1, remaining); activityExpiry.start() }
  }
  onActivityUntilChanged: syncActivity()
  // The run it draws in depends on its visibility, too.
  onManagedChanged: {
    syncActivity()
    if (homeWindow) Qt.callLater(homeWindow.reconcileWidgets)
  }
  Timer { id: activityExpiry; repeat: false; onTriggered: slot.activityVisible = false }
  // Highlighted like a hover while an autohidden bar shows it for activity.
  property bool activityFlash: false
  function flashActivity() { activityFlash = true; flashEnd.restart() }
  Timer { id: flashEnd; interval: root.autoHidePeekMs; onTriggered: slot.activityFlash = false }
  // One identity token per target rather than the targets themselves: a
  // Repeater over QObjects exposes all their properties as roles. It still
  // rebuilds exactly when the targets change; each observer reads its target
  // once from the plain table.
  readonly property var activityMounted: ({ list: [] })
  readonly property var activityTokens: {
    var list = activityTargets
    activityMounted.list = list
    return list.map(function(target) { return String(target) })
  }
  Repeater {
    model: slot.activityTokens
    ActivityObserver {
      required property int index
      target: slot.activityMounted.list[index]
      readonly property bool reveals: slot.managed || !!(slot.memberGroup && slot.memberGroup.visibility === "managed")
      enabledForActivity: reveals || (root.activityPeeks && root.activityPeeksFor(slot.instanceKey, slot.moduleName))
      onActivity: {
        if (root.reconcilingStructure) return
        if (reveals) root.reportActivity(slot.instanceKey)
        root.autoHidePeek(slot)
      }
    }
  }
  readonly property string displayName: trayCustom && moduleSettings.title ? String(moduleSettings.title)
    : BarModel.widgetName(registryMetadata, moduleName)
    || String(moduleName).split(".").pop()
  // A widget that hid itself (the update widget with nothing pending) still
  // has its own button; its placeholder presses that, as a click on the
  // widget would, before falling back to Preferences.
  function hiddenPrimaryTarget() {
    return root.targetsForSlot(slot).find(function(target) {
      return target && typeof target.triggerPress === "function" && target.interactive !== false
        && target.pressable !== false && target.concealed !== true
    }) || null
  }
  function canActivate() {
    if (root.targetsForSlot(slot).some(function(target) { return root.moduleTargetClickable(target) })) return true
    if (activeItem && (typeof activeItem.toggle === "function" || typeof activeItem.open === "function")) return true
    return !!hiddenPrimaryTarget()
  }
  function activate() {
    var targets = root.targetsForSlot(slot)
    for (var target of targets) {
      if (root.moduleTargetClickable(target)) { target.triggerPress(Qt.LeftButton); return true }
    }
    if (activeItem && typeof activeItem.toggle === "function") { activeItem.toggle(); return true }
    if (activeItem && typeof activeItem.open === "function") { activeItem.open(); return true }
    var hidden = hiddenPrimaryTarget()
    if (hidden) { hidden.triggerPress(Qt.LeftButton); return true }
    return false
  }
  // An empty widget hides itself as on Omarchy's bar unless the user placed
  // it (ManagedModel.placeholder); then a fallback icon keeps its place.
  readonly property bool needsPlaceholder: ManagedModel.placeholder(entry, visibilityMode) && (!activeItem || !activeItem.visible || activeItem.opacity === 0 || activeItem.implicitWidth <= 0 || activeItem.implicitHeight <= 0)
  // The widget's own box; drawers and drag images use it as is.
  readonly property real liveNaturalWidth: needsPlaceholder ? root.barSize : activeItem && activeItem.visible ? (root.vertical ? root.barSize : activeItem.implicitWidth) : 0
  readonly property real liveNaturalHeight: needsPlaceholder ? root.barSize : activeItem && activeItem.visible ? activeItem.implicitHeight : 0
  // While the bar window is hidden to remap (a blur change, a screen move),
  // every widget reads as invisible and would measure as an empty
  // placeholder. The window freezes its slots just before it hides: they
  // keep the last real measurements until the widgets are back, so nothing
  // resizes or animates around the remap.
  readonly property bool measureFrozen: !!homeWindow && homeWindow.layoutFrozen === true
  property var frozenMeasure: null
  onMeasureFrozenChanged: {
    frozenMeasure = measureFrozen ? { width: liveNaturalWidth, height: liveNaturalHeight, ink: liveInk, crossInk: liveCrossInk } : null
    if (!measureFrozen) Qt.callLater(updateHold)
  }
  readonly property real naturalWidth: frozenMeasure ? frozenMeasure.width : liveNaturalWidth
  readonly property real naturalHeight: frozenMeasure ? frozenMeasure.height : liveNaturalHeight
  // A tray icon whose app is not running or is passive: it takes no room,
  // and drawers and menus leave it out, as the tray does. (Other widgets
  // with nothing to show keep a placeholder there.)
  readonly property bool blank: trayCustom && !(activeItem && activeItem.present === true)
  // Paints an image and no text (HighlightModel.picture): a menu shows it
  // in the icon cell when it fits.
  readonly property bool pictured: !blank && !!inkItem && HighlightModel.picture(inkItem)
  // The cell: what the widget visibly paints along the bar decides its slot
  // and its highlight, never the box it asks for.
  readonly property Item inkItem: needsPlaceholder ? placeholderButton : activeItem
  // The last result of each measurement below. A value change re-lays the
  // label out in several steps, each re-running the chain; a step that
  // measures what the last one did returns the same object, so nothing
  // downstream (the cell, the hold, the zone fit) runs again for it. Same
  // values in the same frame: only the repeats are skipped.
  readonly property var measureKept: ({})
  function kept(name, next) {
    var last = measureKept[name]
    if (last === next || RenderModel.shallowSame(last, next)) return last
    measureKept[name] = next
    return next
  }
  // A title that holds a width of its own whatever it says (the active window
  // widget's minWidth) fills its box: its divider stands at the box's edge.
  readonly property bool fixedRoom: !root.vertical && !!activeItem && activeItem.minLabelWidth > 0
  readonly property var measuredInk: kept("measured", liveNaturalWidth > 0 && liveNaturalHeight > 0 && inkItem
    ? fixedRoom ? { start: 0, length: liveNaturalWidth, glyph: false } : HighlightModel.inkRect(inkItem, root.vertical) : ({ start: 0, length: 0, glyph: false }))
  // When one kit button is the widget's whole content, measure the text it
  // actually paints: its exact font, its tight glyph bounds and where the
  // text sits. Kit hints give only a width and assume a centred glyph, but
  // icon-font glyphs often overhang their advance box (the speaker is 14 px of
  // ink in a 7.2 px box, so a text button paints it 3.4 px right of centre).
  readonly property Item kitGlyph: inkItem && liveNaturalWidth > 0 ? root.findKitGlyph(inkItem, 0) : null
  readonly property Item glyphText: kitGlyph ? root.findGlyphText(kitGlyph, String(kitGlyph.text), 0) : null
  // An icon button may paint a label beside its glyph (Power's "100%"): the
  // ink spans both.
  readonly property Item labelText: kitGlyph && String(kitGlyph.labelText || "") !== ""
    ? root.findGlyphText(kitGlyph, String(kitGlyph.labelText), 0) : null
  TextMetrics {
    id: kitGlyphMetrics
    font: slot.glyphText ? slot.glyphText.font : Qt.font({ family: Style.font.family })
    text: slot.glyphText ? slot.glyphText.text : ""
  }
  TextMetrics {
    id: kitLabelMetrics
    font: slot.labelText ? slot.labelText.font : Qt.font({ family: Style.font.family })
    text: slot.labelText ? slot.labelText.text : ""
  }
  readonly property var glyphInk: {
    var t = glyphText
    // TextMetrics measures one line; a stacked label (Scratchpeek's "◌" over
    // its count on a vertical bar) is measured from what it paints instead.
    if (!t || !inkItem || t.text === "" || String(t.text).indexOf("\n") >= 0 || Math.abs(Number(t.rotation) % 180) === 90) return null
    var r = kitGlyphMetrics.tightBoundingRect
    if (!(r.width > 0) || !(r.height > 0)) return null
    var geometry = t.x + t.y + t.width + t.height + inkItem.width + inkItem.height
    // Qt aligns a line by its advance, while contentWidth also counts the
    // overhang, so a centred icon-font glyph is drawn (width − advance) / 2 in.
    var advance = kitGlyphMetrics.advanceWidth
    var align = t.horizontalAlignment === Text.AlignHCenter ? (t.width - advance) / 2
      : t.horizontalAlignment === Text.AlignRight ? t.width - advance : 0
    var p = t.mapToItem(inkItem, align + r.x, t.baselineOffset + r.y)
    var l = labelText
    var lr = kitLabelMetrics.tightBoundingRect
    if (!l || !(lr.width > 0)) return kept("glyph", { x: p.x, y: p.y, width: r.width, height: r.height })
    var labelGeometry = l.x + l.y + l.width + l.parent.x + l.parent.width
    var q = l.mapToItem(inkItem, lr.x, l.baselineOffset + lr.y)
    var x0 = Math.min(p.x, q.x), y0 = Math.min(p.y, q.y)
    return kept("glyph", { x: x0, y: y0, width: Math.max(p.x + r.width, q.x + lr.width) - x0,
      height: Math.max(p.y + r.height, q.y + lr.height) - y0 })
  }
  readonly property var liveInk: !glyphInk ? measuredInk : kept("live", root.vertical
    ? { start: glyphInk.y, length: glyphInk.height, glyph: measuredInk.glyph || glyphInk.width <= CellModel.GLYPH_INK }
    : { start: glyphInk.x, length: glyphInk.width, glyph: glyphInk.width <= CellModel.GLYPH_INK })
  readonly property var liveCrossInk: !root.vertical || liveNaturalWidth <= 0 || !inkItem ? null
    : kept("cross", glyphInk ? { start: glyphInk.x, length: glyphInk.width, glyph: glyphInk.width <= CellModel.GLYPH_INK }
    : HighlightModel.inkRect(inkItem, false))
  readonly property var ink: frozenMeasure ? frozenMeasure.ink : liveInk
  readonly property var crossInk: frozenMeasure ? frozenMeasure.crossInk : liveCrossInk
  // Only free text is capped: a compound (workspaces), a vertical stack or a
  // widget that limits itself (the menu bar) keeps its length.
  // In a drawer the cell is the drawer's size (drawerTokens), not the bar's.
  readonly property var slotTokens: drawerHost ? root.drawerTokens : root.metricsOf(homeWindow).tokens
  readonly property var cellPlace: kept("place", CellModel.place(slotTokens, ink.length, CellModel.isGlyph(ink.length, ink.glyph),
    !root.vertical && !manyTargets && !fixedRoom && CellModel.capsText(root.canonicalWidgetId(moduleName))))
  readonly property real landingExtent: naturalWidth > 0 && naturalHeight > 0 ? cellPlace.extent : 0
  // A value that gets narrower keeps its width for a while, so flickering
  // values never make the bar breathe; it grows at once.
  property real heldExtent: 0
  property real shrinkAt: 0
  // The hold starts once the widget has settled, so its first measurements
  // while loading are never held.
  property bool holdArmed: false
  Timer { interval: 2000; running: true; onTriggered: slot.holdArmed = true }
  // The hold is for a value changing in place, not for a new layout: a
  // retained slot that changes orientation, bar size or spacing starts fresh.
  readonly property string holdLayout: root.vertical + "|" + slotTokens.bar + "|" + root.spacingMode + "|" + root.widgetSpacing
  property string heldLayout: ""
  onHoldLayoutChanged: Qt.callLater(updateHold)
  // The hold also waits out a remap freeze (measureFrozen).
  function updateHold() {
    if (!root || measureFrozen) return
    var target = landingExtent
    var relayout = heldLayout !== holdLayout
    heldLayout = holdLayout
    // A widget that animates its own width (the tray's reveal) opts out:
    // holding would leave its island wide after it closes.
    var holds = !(activeItem && activeItem.powerbarWidthHold === false)
    if (!(target > 0) || claim === "" || !holdArmed || relayout || !holds) { heldExtent = target; shrinkAt = 0; holdTimer.stop(); return }
    var now = Date.now()
    var h = CellModel.hold(heldExtent, target, now, root.widthHoldMs, shrinkAt, slotTokens.cell)
    heldExtent = h.value
    shrinkAt = h.shrinkAt
    if (shrinkAt > 0) { holdTimer.interval = Math.max(1, shrinkAt - now); holdTimer.restart() } else holdTimer.stop()
  }
  // Deferred: a widget's size can change while its cell is being measured.
  onLandingExtentChanged: Qt.callLater(updateHold)
  onClaimChanged: Qt.callLater(updateHold)
  Timer { id: holdTimer; repeat: false; onTriggered: slot.updateHold() }
  readonly property real heldPad: Math.max(0, heldExtent - landingExtent)
  readonly property real cellExtent: landingExtent > 0 ? landingExtent + heldPad : 0
  readonly property real cellLength: cellPlace.cell + heldPad
  // Where the widget's own stretch starts: after a drop gap opened before it.
  readonly property real cellLead: root.vertical ? animatedInsetY : animatedInsetX
  readonly property real cellSpill: cellPlace.spill + heldPad / 2
  // Along the bar the ink centres in its cell; across a vertical bar it
  // centres on the bar's centre line, whatever box the widget laid out.
  readonly property real inkShift: cellPlace.inkStart + heldPad / 2 - ink.start
  readonly property real crossShift: crossInk && crossInk.length > 0 ? naturalWidth / 2 - (crossInk.start + crossInk.length / 2) : 0
  // A widget built of several targets keeps its length (no cap). Sizing
  // reads only this count: what is drawn depends on the size.
  readonly property bool manyTargets: !!activeItem && root.targetsForSlot(slot).length > 1
  // The targets drawn in the slot, when there are several (workspaces,
  // revealed indicators); their order along the bar is compoundParts'.
  readonly property var compoundTargets: {
    var targets = activeItem ? root.targetsForSlot(slot).filter(function(t) { return root.targetPainted(t, slot) }) : []
    return targets.length > 1 ? targets : []
  }
  readonly property var compoundParts: compoundThumb.parts
  // The part the keyboard cursor is on (BarKeys), or -1.
  readonly property int keysPart: keysCursor ? root.barKeys.partIn(slot) : -1
  // The part nearest a point along the slot, or -1.
  function partAt(along) { return compoundThumb.nearest(along) }
  // While settling, the committed slot keeps the extent of the drop gap it
  // replaces, then eases to its own size so neighbours never step.
  readonly property real settleExtraWidth: settleHidden
    ? Math.max(0, root.dragGapWidth - cellExtent) : 0
  readonly property real settleExtraHeight: settleHidden
    ? Math.max(0, root.dragGapHeight - cellExtent) : 0
  // The slot's length along the bar by its own rules: the zone fit's input,
  // so it never depends on the fit's result. A folded slot takes no space;
  // a yielded one keeps its space.
  readonly property real fitExtent: claim !== "" && (!preview.hidden || preview.holdSpace)
    ? cellExtent + (root.vertical ? settleExtraHeight : settleExtraWidth)
      + ((preview.before || preview.after) ? (root.vertical ? root.dragGapHeight : root.dragGapWidth) : 0) : 0
  readonly property real layoutExtent: fitFolded ? 0 : fitExtent
  targetWidth: root.vertical ? naturalWidth : layoutExtent
  // Across a horizontal bar every slot is at least the bar's thickness and the
  // widget's box is centred in it, so a widget shorter than the bar (the Agent
  // Orchestrator reports 27 px on a 38 px bar) never sits at the top.
  readonly property real crossLength: naturalHeight > 0 ? Math.max(naturalHeight, root.barSize) : 0
  readonly property real crossCentre: (crossLength - naturalHeight) / 2
  targetHeight: !root.vertical ? crossLength : layoutExtent
  targetInsetX: !root.vertical && preview.before ? root.dragGapWidth : 0
  targetInsetY: root.vertical && preview.before ? root.dragGapHeight : 0
  motionEnabled: root.animationsEnabled && !drawerHost && !root.dragHandover
  motionDuration: root.dragMotionActive ? root.dragMotionDuration : MotionModel.SLOT_MS
  // An activity reveal opens after its neighbours have yielded, an
  // inline expansion only when it makes some yield.
  motionDelay: root.animationsEnabled && managed && (activityVisible || inlineShown && homeWindow.inlineGiveWay) && !hovered && !root.dragMotionActive ? MotionModel.GIVE_WAY_MS : 0
  motionEasing: root.dragMotionActive ? root.dragMotionEasing : Easing.OutCubic
  motionOvershoot: 0
  z: modulePointer.dragging ? 100 : shiftLead ? 1 : 0

  IndicatorReveal {
    widget: slot.activeItem
    held: root.centerSectionRevealHeld && !root.centerHoverRevealSuppressed
  }

  // The whole slot, gutters included, is the widget's hover area on the bar.
  readonly property bool stopHovered: slotHover.hovered
  HoverHandler {
    id: slotHover
    enabled: slot.mainVisible && !root.barHidden && !preferencesPane.opened && !root.barDragSource
    onHoveredChanged: {
      var window = root.targetWindow(slot)
      if (!window || !window.managedDrawer) return
      // Another stop than the open drawer's source: it gives way first, so
      // the highlight and tooltip that follow never share the bar with it.
      if (hovered) window.managedDrawer.pointerOnStop(slot)
      if (hovered && slot.groupHeader) window.managedDrawer.sourceEnterGroup(slot.entry.powerbarGroupId, slot)
      // Leaving a group's icon starts its drawer's grace in every mode, the
      // menu mode's included (GROUP-37).
      else if (slot.groupHeader) window.managedDrawer.sourceLeave(slot.region)
      // Inline mode: only the dots expand a zone; moving on to another zone
      // collapses the expanded one at once, as a drawer would switch.
      else if (root.onDemandInline && !slot.groupHeader) {
        var asked = (window.inlineZone || window.inlineRequest).split(":")[0]
        if (hovered && asked && asked !== slot.region && !root.barDragSource) window.inlineAsk("")
      }
      // Menu mode: only the dots open a zone's menu.
      else if (root.onDemandMenu) return
      else if (hovered) window.managedDrawer.sourceEnter(slot.region, function() { return slot.stopHovered })
      else window.managedDrawer.sourceLeave(slot.region)
    }
  }

  Component.onCompleted: { root.registerModuleSlot(slot); syncActivity(); Qt.callLater(updateHold) }
  Component.onDestruction: {
    if (root.barDragSource === slot || (root.barDragPendingDrop && root.barDragPendingDrop.slot === slot)) root.clearBarDrag(true)
    root.forgetSlotTargets(slot)
    root.unregisterModuleSlot(slot)
  }

  DropOutline {
    bar: root
    onDemand: root.barDragLandsOnDemand
    readonly property real slotLength: root.alongSize(slot)
    readonly property real insetLength: root.vertical ? slot.animatedInsetY : slot.animatedInsetX
    readonly property var hostWindow: root.targetWindow(slot)
    open: slot.mainVisible && (slot.preview.before || slot.preview.after)
    glide: hostWindow ? hostWindow.dropGlide || null : null
    glideKey: slot.region
    gapStart: slot.preview.before ? 0 : slot.cellExtent + (root.vertical ? slot.settleExtraHeight : slot.settleExtraWidth)
    gapLength: !open ? 0 : slot.preview.before ? insetLength : Math.max(0, slotLength - gapStart)
  }

  Item {
    id: presentation
    property var powerbarSlotOwner: slot
    // A menu row may hold it in a clip of its own (ManagedDrawer nativeParent).
    parent: slot.drawerHost ? slot.drawerHost.nativeParent || slot.drawerHost : slot
    // A widget off the bar (yielded to a moment, folded, waiting behind its
    // dots) keeps its box where the bar used to put it, and Qt still hovers
    // disabled and transparent items: it would take the pointer from
    // whatever now sits there (the centre's dots) and show its own tooltip.
    // Once faded out it is parked far away. Not hidden: a widget's
    // visibility can change its own size, which the zone fit reads.
    readonly property bool parked: !slot.drawerHost && !slot.mainVisible && opacity === 0
    x: parked ? -100000 : slot.drawerHost ? slot.drawerHost.nativeX : slot.animatedInsetX + (root.vertical ? slot.crossShift : slot.inkShift)
    y: slot.drawerHost ? slot.drawerHost.nativeY : slot.animatedInsetY + (root.vertical ? slot.inkShift : slot.crossCentre)
    width: slot.naturalWidth
    height: slot.naturalHeight
    opacity: slot.drawerHost ? (slot.drawerHost.showNative === false ? 0 : 1) : slot.mainVisible && !slot.preview.hidden && !slot.settleHidden ? 1 : 0
    Behavior on opacity {
      enabled: root.animationsEnabled && !slot.drawerHost && (slot.fitMotion || slot.fitYielded || slot.fitFolded)
      YieldFade { leaving: slot.fitYielded || slot.fitFolded; outMs: slot.fitYielded ? MotionModel.GIVE_WAY_MS : MotionModel.FOLD_OUT_MS }
    }
    enabled: !!slot.drawerHost || slot.mainVisible
  DragHandler {
    id: drawerDrag
    target: null
    enabled: !!slot.drawerHost && !slot.drawerHost.rowDrags && slot.drawerHost.showNative !== false
    acceptedButtons: Qt.LeftButton
    property point lastScene
    // The drawer row hosting this widget, held for the drag (ManagedDrawer.dragMount).
    property Item heldMount: null
    onCentroidChanged: if (active) { lastScene = centroid.scenePosition; root.updateIconDrag(lastScene, slot) }
    onActiveChanged: {
      if (active) {
        lastScene = centroid.scenePosition
        heldMount = slot.drawerHost
        if (heldMount && heldMount.hostDrawer) heldMount.hostDrawer.dragMount = heldMount
        // Offset from where the button went down, as the bar's own drag.
        if (!root.beginIconDrag(slot, root.targetWindow(slot), lastScene,
            (presentation.x + centroid.pressPosition.x),
            (presentation.y + centroid.pressPosition.y))) releaseMount()
      } else {
        root.releaseIconDrag(lastScene, slot, releaseMount)
      }
    }
    function releaseMount() {
      var mount = heldMount
      heldMount = null
      if (mount && mount.hostDrawer) mount.hostDrawer.releaseDrag(mount)
    }
  }
  HoverHandler { id: moduleHover }

  WidgetButton {
    id: placeholderButton
    property bool powerbarPlaceholder: true
    visible: slot.needsPlaceholder
    anchors.fill: parent
    bar: root
    text: PreferencesModel.icon(slot.moduleName)
    // Only while it shows: canActivate() reads the widget's targets, which
    // change with every opacity step of a widget that is drawn.
    tooltipText: !slot.needsPlaceholder ? "" : slot.displayName + " is inactive. " + (slot.canActivate() ? "Click to open it." : "Click to set it up.")
    onPressed: {
      if (!slot.activate()) preferencesPane.show(root.targetWindow(slot).screen)
    }
  }

  Loader {
    id: componentLoader
    active: !slot.qmlCustom && !slot.registered
    sourceComponent: slot.groupHeader ? groupButtonComponent : slot.commandCustom ? customCommandModuleComponent
      : slot.trayCustom ? trayItemComponent : emptyModuleComponent
    anchors.fill: parent
    onLoaded: {
      slot.injectProps()
      Qt.callLater(slot.injectProps)
    }
  }

  Loader {
    id: registryLoader
    active: slot.registered
    sourceComponent: slot.registered ? slot.registryComponent : null
    anchors.fill: parent
    onLoaded: {
      slot.injectProps()
      Qt.callLater(slot.injectProps)
    }
  }

  Loader {
    id: qmlLoader
    active: slot.qmlCustom
    source: slot.qmlCustom ? root.customModuleSource(slot.entry) : ""
    anchors.fill: parent
    onLoaded: {
      slot.injectProps()
      Qt.callLater(slot.injectProps)
    }
  }

  }
  // Hover, activity and an open panel share one highlight: the slot's cell,
  // centred on the slot, one inset from the bar's edges, one nested radius.
  // It is drawn in the zone's highlight layer, beneath the widgets. The layer
  // moves with its zone, so the highlight re-places only when geometry
  // changes, never per frame.
  // The keyboard cursor: the slot's own highlight, outlined (KEYS-69).
  readonly property bool keysCursor: root.barKeys.here && root.barKeys.cursor === slot && !slot.drawerHost
    && !(root.barKeys.drawer && !root.barKeys.previewing)
  HoverHighlight {
    id: barHighlight
    readonly property var hostWindow: root.targetWindow(slot)
    cornerHost: hostWindow
    readonly property Item hostLayer: hostWindow && hostWindow.highlightLayers ? hostWindow.highlightLayers[slot.region] || null : null
    parent: hostLayer || presentation
    // A slot still at no width has no place yet (positioners skip it until
    // it grows): an expansion's widget the keyboard cursor lands on lights
    // once its zone has placed it, not for a frame at the zone's start.
    hovered: (slot.hovered || slot.activityFlash || slot.preview.into || slot.keysCursor) && slot.mainVisible && slot.width > 0 && !slot.dragSource && (!root.barHidden || slot.activityFlash) && !preferencesPane.opened
    outlined: slot.keysCursor && hovered
    // A group icon shows the open fill while its drawer is open. Only on
    // the bar: a member's panel opened from its drawer lights its row.
    selected: (slot.panelOpen || slot.drawerOpen) && slot.mainVisible && !slot.dragSource
    motionEnabled: root.animationsEnabled
    glide: hostWindow ? hostWindow.highlightGlide || null : null
    glideKey: slot.region
    hoverColor: slot.compoundTargets.length > 1 && !slot.activityFlash ? root.onBarTrackColor : root.onBarHoverColor
    selectedColor: root.onBarSelectedColor
    readonly property Item island: hostWindow && hostWindow.zoneIslands ? hostWindow.zoneIslands[slot.region] || null : null
    older: shown && root.spacingMode === "gaps" && (hostWindow && hostWindow.moduleItems || []).some(function(other) {
      var h = other && other.highlightItem
      if (!h || h === barHighlight || !h.shown || h.parent !== barHighlight.parent || h.litAt <= barHighlight.litAt) return false
      return Math.min(x + width, h.x + h.width) > Math.max(x, h.x) && Math.min(y + height, h.y + h.height) > Math.max(y, h.y)
    })
    onShownChanged: {
      if (shown) litAt = ++root.highlightClock
      place()
    }
    // A widget the keyboard lands on before it has grown is placed too: its
    // cell centred where it starts (KEYS-12).
    function place() {
      var host = barHighlight.parent
      if (!host || (root.vertical ? slot.width : slot.height) <= 0) return
      var g = root.cellHighlight(slot, host, barHighlight.hostLayer || host, slot.cellLength, slot.cellLead, slot.cellExtent)
      x = g.x; y = g.y; width = g.width; height = g.height; rounding = g.radius
    }
    GeometryObserver {
      target: barHighlight.shown ? slot : null
      host: barHighlight.parent
      onChanged: Qt.callLater(barHighlight.place)
    }
    Connections {
      target: barHighlight.shown ? root : null
      function onMetricsChanged() { Qt.callLater(barHighlight.place) }
    }
    // A drop gap that moves from before the widget to after it leaves the
    // slot's box where it was: only the widget's stretch inside it moves.
    Connections {
      target: barHighlight.shown ? slot : null
      function onCellLeadChanged() { Qt.callLater(barHighlight.place) }
      function onCellExtentChanged() { Qt.callLater(barHighlight.place) }
    }
  }

  // The thumb over the hovered target of a compound (the pointer's, or the
  // keyboard cursor's part), nested at the track's curve: side
  // min(T, pitch − 1).
  Rectangle {
    id: compoundThumb
    readonly property var targets: slot.compoundTargets
    property int metricsRevision: 0
    function refreshCentres() { metricsRevision++ }
    // The targets inside the slot, in bar order, with their centres.
    readonly property var parts: {
      var revision = metricsRevision
      if (!barHighlight.hovered || barHighlight.selected || slot.activityFlash) return []
      var along = root.alongSize(slot)
      return targets.map(function(t) {
        var p = t.mapToItem(slot, t.width / 2, t.height / 2)
        return { target: t, centre: root.along(p) }
      }).filter(function(part) { return part.centre >= 0 && part.centre <= along })
        .sort(function(a, b) { return a.centre - b.centre })
    }
    readonly property var centres: parts.map(function(part) { return part.centre })
    readonly property real pitch: {
      var d = []
      for (var n = 1; n < centres.length; n++) d.push(Math.abs(centres[n] - centres[n - 1]))
      d.sort(function(a, b) { return a - b })
      return d.length ? d[Math.floor(d.length / 2)] : slot.slotTokens.thickness
    }
    readonly property var geometry: CellModel.thumb(slot.slotTokens, pitch, root.islandRounding)
    readonly property real pointer: root.along(slotHover.point.position)
    function nearest(at) {
      var best = -1, distance = Infinity
      for (var n = 0; n < centres.length; n++) {
        var d = Math.abs(centres[n] - at)
        if (d < distance) { distance = d; best = n }
      }
      return best
    }
    readonly property int index: slot.keysPart >= 0 && slot.keysPart < centres.length ? slot.keysPart
      : slotHover.hovered ? nearest(pointer) : -1
    parent: barHighlight.hostLayer || slot
    visible: centres.length > 1 && index >= 0 && barHighlight.hovered && !barHighlight.selected && !slot.activityFlash
    width: geometry.side
    height: geometry.side
    // In a rounded outer corner it nests in the curve as the track does
    // (LOOK-150); the corners are in the layer's coordinates, as x and y.
    property var arcs: []
    readonly property var corners: CellModel.nestedCorners(compoundThumb, arcs, geometry.radius)
    radius: corners.tl
    topLeftRadius: corners.tl
    topRightRadius: corners.tr
    bottomLeftRadius: corners.bl
    bottomRightRadius: corners.br
    color: root.onBarHoverColor
    z: 1
    Accessible.ignored: true
    onVisibleChanged: place()
    onIndexChanged: place()
    onCentresChanged: Qt.callLater(place)
    // Identity tokens, as for the activity observers above.
    readonly property var mounted: ({ list: [] })
    readonly property var targetTokens: {
      var list = targets
      mounted.list = list
      return list.map(function(target) { return String(target) })
    }
    Repeater {
      model: barHighlight.hovered && !barHighlight.selected && !slot.activityFlash ? compoundThumb.targetTokens : []
      GeometryObserver {
        required property int index
        target: compoundThumb.mounted.list[index]
        host: slot
        onChanged: Qt.callLater(compoundThumb.refreshCentres)
      }
    }
    function place() {
      var layer = compoundThumb.parent
      if (!visible || !layer || index < 0) return
      var o = slot.mapToItem(layer, 0, 0)
      var strip = barHighlight.hostLayer || layer
      var s = strip.mapToItem(layer, 0, 0)
      var along = root.along(o) + centres[index] - width / 2
      var cross = root.vertical ? s.x + (strip.width - width) / 2 : s.y + (strip.height - height) / 2
      x = root.vertical ? cross : along
      y = root.vertical ? along : cross
      var host = barHighlight.hostWindow
      arcs = host && typeof host.outerArcs === "function" ? host.outerArcs(layer) : []
    }
    GeometryObserver {
      target: compoundThumb.visible ? slot : null
      host: compoundThumb.parent
      onChanged: Qt.callLater(compoundThumb.place)
    }
    Connections {
      target: compoundThumb.visible ? root : null
      function onMetricsChanged() { Qt.callLater(compoundThumb.place) }
    }
  }

  // A group's count rides its cell's top-right corner at 45° and stays 1 px
  // inside the island, drawn in the highlight layer so the slot's clip never
  // cuts it.
  Rectangle {
    id: cellBadge
    readonly property var info: slot.groupHeader && slot.activeItem && slot.activeItem.badge ? slot.activeItem.badge : null
    parent: barHighlight.hostLayer || slot
    visible: !!info && !!slot.groupConfig && !!slot.groupConfig.badge && info.count > 0
      && slot.mainVisible && slot.width > 0 && slot.height > 0 && !slot.preview.hidden && !slot.dragSource
    width: Math.max(Style.space(12), cellBadgeLabel.implicitWidth + Style.space(5))
    height: Style.space(12)
    radius: height / 2
    z: 8
    color: info && info.urgent ? Commons.Color.urgent : Commons.Color.accent
    Accessible.ignored: true
    onVisibleChanged: place()
    onWidthChanged: place()
    function place() {
      var layer = cellBadge.parent
      if (!visible || !layer || slot.width <= 0 || slot.height <= 0) return
      var g = root.cellHighlight(slot, layer, barHighlight.hostLayer || layer, slot.cellLength, slot.cellLead, slot.cellExtent)
      var isl = barHighlight.island
      var m = root.islands && isl && isl.visible ? isl.mapToItem(layer, 0, 0) : null
      var r = m ? { x: m.x, y: m.y, width: isl.width, height: isl.height }
        : { x: 0, y: 0, width: layer.width, height: layer.height }
      var p = CellModel.badge({ x: g.x - r.x, y: g.y - r.y, width: g.width, height: g.height, radius: g.radius },
        { width: r.width, height: r.height }, { width: width, height: height })
      x = r.x + p.x
      y = r.y + p.y
    }
    GeometryObserver {
      target: cellBadge.visible ? barHighlight.island : null
      host: cellBadge.parent
      onChanged: Qt.callLater(cellBadge.place)
    }
    GeometryObserver {
      target: cellBadge.visible ? slot : null
      host: cellBadge.parent
      onChanged: Qt.callLater(cellBadge.place)
    }
    Connections {
      target: cellBadge.visible ? root : null
      function onMetricsChanged() { Qt.callLater(cellBadge.place) }
    }
    Connections {
      target: cellBadge.visible ? slot : null
      function onCellLeadChanged() { Qt.callLater(cellBadge.place) }
      function onCellExtentChanged() { Qt.callLater(cellBadge.place) }
    }
    Text {
      id: cellBadgeLabel
      anchors.centerIn: parent
      textFormat: Text.PlainText
      text: !cellBadge.info ? "" : cellBadge.info.count > 99 ? "99+" : String(cellBadge.info.count)
      color: Commons.Color.background
      font.family: Style.font.family
      font.pixelSize: Style.font.caption
    }
  }

  MouseArea {
    id: modulePointer

    property bool dragging: false
    property bool suppressClick: false
    property real pressedX: 0
    property real pressedY: 0
    readonly property bool canReorder: root.canWriteConfig()
    readonly property real dragThreshold: Style.space(4)

    anchors.fill: parent
    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
    enabled: root.barDragSource === slot || (slot.mainVisible && slot.visible && slot.width > 0 && slot.height > 0)
    propagateComposedEvents: true
    // Hit-testing scans every click target, so it runs only while the
    // pointer is over the slot: elsewhere the shape is never shown. The
    // slot's own hover gives the position (this area is not hover-enabled,
    // so mouseX only follows a press). No hover handler on this area: it
    // sits above the widget and would keep the pointer from the widget's
    // own buttons (their hover state and tooltips).
    cursorShape: dragging ? Qt.ClosedHandCursor
      : !slotHover.hovered && !pressed ? Qt.ArrowCursor
      : root.moduleClickTargetAt(slot, pressed ? mouseX : slotHover.point.position.x, pressed ? mouseY : slotHover.point.position.y)
        ? Qt.PointingHandCursor : Qt.ArrowCursor
    // Do not assign drag.target here: ModuleSlot is owned by Row/Column
    // positioners, and mutating slot.x/slot.y can leave stale offsets that
    // make neighboring modules overlap after a small aborted drag.

    onPressed: function(mouse) {
      dragging = false
      suppressClick = false
      pressedX = mouse.x
      pressedY = mouse.y
      root.clearBarDrag()
    }

    onPositionChanged: function(mouse) {
      if (!canReorder || !(mouse.buttons & Qt.LeftButton)) return

      var distance = Math.abs(mouse.x - pressedX) + Math.abs(mouse.y - pressedY)
      if (distance >= dragThreshold) {
        if (!dragging) {
          var scenePoint = slot.mapToItem(null, mouse.x, mouse.y)
          // The ghost is the widget's own box, which sits shifted inside its cell.
          dragging = root.beginIconDrag(slot, root.targetWindow(slot), scenePoint,
            (pressedX - presentation.x), (pressedY - presentation.y))
        }
      }

      if (dragging) {
        var scenePoint = slot.mapToItem(null, mouse.x, mouse.y)
        root.updateIconDrag(scenePoint, slot)
      }
    }

    onReleased: function(mouse) {
      var wasDragging = dragging

      if (wasDragging) suppressClick = true

      dragging = false

      if (wasDragging) {
        root.releaseIconDrag(slot.mapToItem(null, mouse.x, mouse.y), slot)
        mouse.accepted = true
      } else if (!wasDragging) {
        mouse.accepted = false
      }
    }

    onCanceled: {
      dragging = false
      suppressClick = false
      if (root.barDragSource === slot) root.clearBarDrag()
    }

    onClicked: function(mouse) {
      if (suppressClick) {
        suppressClick = false
        mouse.accepted = true
        return
      }

      if (slot.drawerHost) slot.activate()
      else if (!root.pressModuleClickTarget(slot, mouse.button, mouse.x, mouse.y)) mouse.accepted = false
    }
  }

  onPluginApiIdChanged: Qt.callLater(root.prunePluginBarApis)
  onActiveItemChanged: {
    Qt.callLater(injectProps)
    if (!groupHeader && activeItem) root.widgetLoaded(instanceKey)
  }
  onModuleSettingsChanged: injectProps()
  // Which edge of the widget stays put, as Omarchy tells it: at the bar's end
  // a title with a width of its own draws its divider and opens its list
  // inwards. "start" is not passed on: it turns the indicators' reveal round,
  // which Powerbar places itself.
  readonly property string fixedEdge: region === "right" && !drawerHost ? "end" : "center"
  onFixedEdgeChanged: injectProps()

  function injectProps() {
    // A queued injection can outlive its slot during a layout/plugin reload.
    if (!root || groupHeader) return
    var target = activeItem
    if (!target) return
    if ("bar" in target) target.bar = firstParty
      ? root : root.pluginBarApiFor(pluginApiId, moduleName, registered)
    if ("moduleName" in target) target.moduleName = moduleName
    if ("settings" in target) target.settings = moduleSettings
    if ("fixedEdge" in target) target.fixedEdge = fixedEdge
    root.sizeDrawnIcons(target)
  }

  Component {
    id: groupButtonComponent
    WidgetButton {
      id: groupButton
      bar: root
      readonly property var group: slot.groupConfig
      readonly property string preferredFace: group ? group.face : "glyph"
      // A side bar has no room for a name across it: groups show their icon
      // there, and their name on hover.
      readonly property bool nameHidden: root.vertical && preferredFace !== "glyph"
      readonly property string face: nameHidden ? "glyph" : preferredFace
      readonly property var badge: group ? root.groupBadge(group.id, root.targetWindow(slot)) : ({ count: 0, urgent: false })
      // Your own image, or an icon in another font beside the name, is
      // drawn as runs (GroupFace); everything else is the kit's one string.
      readonly property bool runs: !!group && GroupsModel.needsRuns(group, face)
      text: runs ? "" : !group ? "󰉋" : face === "text" ? group.label
        : face === "both" ? group.icon + "  " + group.label : group.icon
      fontFamily: face === "glyph" ? (GroupsModel.groupIconFont(group) || Style.font.family) : Style.font.family
      hasVisualContent: runs || text !== ""
      fixedWidth: runs && !root.vertical ? faceRuns.implicitWidth + scaledHorizontalMargin * 2 : -1
      fixedHeight: runs && root.vertical ? faceRuns.implicitHeight + scaledVerticalPadding * 2 : -1
      // What the runs paint along the bar, for the slot's ink (HighlightModel).
      readonly property real paintedWidth: runs ? faceRuns.paintedWidth : 0
      GroupFace {
        id: faceRuns
        visible: groupButton.runs
        anchors.centerIn: parent
        group: groupButton.runs ? groupButton.group : null
        faceMode: groupButton.face
        color: groupButton.foreground
        fontFamily: Style.font.family
        fontSize: groupButton.fontSize
      }
      tooltipText: group && (nameHidden || (group.tooltip === undefined ? face === "glyph" : group.tooltip))
        ? group.label : ""
      onPressed: function(button) {
        var window = root.targetWindow(slot)
        if (!window) return
        if (button === Qt.RightButton) root.showGroups(window.screen, slot.entry.powerbarGroupId)
        else if (button === Qt.LeftButton) window.managedDrawer.toggleGroup(slot.entry.powerbarGroupId, slot)
      }
    }
  }

  Component {
    id: customCommandModuleComponent
    CustomCommandModule { entry: slot.entry }
  }

  // An icon moved out of Omarchy's tray (TrayItemsModel.js).
  Component {
    id: trayItemComponent
    TrayItemWidget { host: root; entry: slot.entry }
  }
}
