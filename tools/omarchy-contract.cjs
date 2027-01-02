#!/usr/bin/env node
// omarchy-contract.cjs: does the installed Omarchy still provide everything
// Powerbar relies on? Run after every Omarchy update (tools/validate.sh runs it).
//   node tools/omarchy-contract.cjs [OMARCHY_PATH]   (default $OMARCHY_PATH, else /usr/share/omarchy)
// Each failure names the Omarchy file, the exact text that went missing and
// what it breaks in Powerbar, so a fix starts from the right place:
//   contract drift: shell/shell.qml: shell.bar.summonBarWidget(id)
//       breaks: `omarchy-shell shell summon` does nothing
// Five kinds of check:
//   1. CONTRACT: literal lines in Omarchy's files that Powerbar depends on (the
//      host handing the bar its config, the shell facade, the widget kit
//      properties Powerbar reads, commands, state files, bind forms). When one
//      is missing, read what replaced it in that file and adapt Powerbar
//      keeping the older form working, then add the new line here as an
//      alternative after the old one.
//   2. Theme tokens: every Style.* and Commons.Color.* path Powerbar's own
//      files use, found automatically, must be declared in Omarchy's Commons.
//   3. qs.Commons singletons and qs.Ui types Powerbar uses must be registered,
//      and no type registered in either qmldir may collide with Powerbar's
//      own top-level *.qml filenames (an import would shadow Powerbar's file).
//   4. Additions, not only removals, in the surfaces Powerbar mirrors: the
//      plugin facade (Ui/PluginBarApi.qml) against what Powerbar fills in
//      it and what its own bar offers Omarchy's widgets, both ways; and the
//      required properties of the qs.Ui types Powerbar creates.
//   5. What Powerbar reads from outside the shell's files: the display
//      cutouts file (the path Omarchy's bar reads, and its panels through
//      NotchModel.parseCutouts) and the text `hyprctl binds` prints, taken
//      from the format string in the installed Hyprland binary
//      ($HYPRLAND_BIN, else /usr/bin/Hyprland) and read back through
//      ShortcutModel.parseBinds, so no running Hyprland is needed.
// Not covered: Quickshell's own API (IpcHandler, FileView, PopupWindow...)
// and Hyprland's (hyprctl repl, hl.is_key_down, hl.define_submap); the QML
// tests, startup probe and tools/smoke.sh exercise those.
"use strict"
const fs = require("fs")
const path = require("path")

// omarchy-theme-set, and the compiled program it runs since r9881, whose paths
// are looked for as text in it.
const THEME_SET = ["bin/omarchy-theme-set", "/usr/bin/omarchy-theme-core"]
const RUNS_CORE = "exec omarchy-theme-core set \"$@\""
const CORE_STATE = [RUNS_CORE, ".local/state/omarchy/current"]
const CORE_THEMES = [RUNS_CORE, "/omarchy/themes"]
const CONTRACT = [
  ["shell/shell.qml", "if (\"shell\" in target) target.shell = shell.pluginShellFor(manifest)", "no shell facade: config writes and inline widget updates stop"],
  ["shell/shell.qml", "if (\"manifest\" in target) target.manifest = shell.publicPluginManifest(manifest)", "`status`/`build` lose the id and version"],
  ["shell/shell.qml", "if (\"barWidgetRegistry\" in target) target.barWidgetRegistry = shell.pluginBarWidgetRegistryFor(manifest)", "no widget resolves"],
  ["shell/shell.qml", "if (\"barConfig\" in target) target.barConfig = shell.barConfigFor(manifest)", "bar config never delivered"],
  ["shell/shell.qml", "if (\"omarchyPath\" in target) target.omarchyPath = shell.omarchyPath", "omarchyPath only from the environment"],
  ["shell/shell.qml", "bar.barConfig = shell.barConfigFor(shell.activeBarManifest)", "shell.json edits stop reaching the bar live"],
  ["shell/shell.qml", "var configured = Util.canonicalWidgetId(String(config.id || \"\"))", "bar.id stops selecting Powerbar; config writes refused"],
  ["shell/shell.qml", "&& manifest.kinds.indexOf(\"bar\") !== -1", "Powerbar no longer offered as a bar"],
  ["shell/shell.qml", "path: shell.statePath + \"/current/theme/unpacked/shell.json\"", "a theme's own bar layout is not seen (ThemeLayoutModel): the user's groups would be pruned under it"],
  ["shell/shell.qml", "path: shell.statePath + \"/theme-layout-edits.json\"", "ThemeKeep.sh can't tell the user's choice of bar for a theme"],
  ["shell/shell.qml", "shellConfig = ThemeLayout.lay(ownShellConfig, themeLayout, themeEdits[themeNameFile.text().trim()])", "a theme's layout is laid over the config another way (ThemeLayoutModel)"],
  ["shell/shell.qml", "var parts = ThemeLayout.split(payload, ownShellConfig, themeLayout, themeEdits[name])", "edits under a layout theme may reach the user's own layout"],
  ["shell/plugins/bar/widgets/ActiveWindow.qml", "readonly property int minLabelWidth:", "a fixed-width title is measured by its text again (ModuleSlot fixedRoom)"],
  ["shell/Ui/BarWidget.qml", "property string fixedEdge: \"center\"", "the active window widget's divider (ModuleSlot fixedEdge)"],
  ["shell/Commons/Border.qml", "{ image: \"file://\" + Commons.Color.currentThemePath + \"/\" + frame })", "picture frames paint over islands (AppearanceModel.frameFits)"],
  ["shell/services/PluginRegistry.qml", "if (manifest.schemaVersion !== 1) {", "manifest.json rejected"],
  ["shell/services/PluginShellApi.qml", "function mutateShellConfig(mutator) {", "every config write fails (\"Could not save\")"],
  ["shell/shell.qml", "var scoped = { bar: JSON.parse(JSON.stringify(config.bar || {})) }", "ConfigStore mutators expect config.bar only"],
  ["shell/shell.qml", "return hasCurrentBarCapabilities() ? shell.mutatePluginBarConfig(mutator) : false", "writes need the bar kind; else reported failed"],
  ["shell/services/PluginShellApi.qml", "function pluginShellForBarEntry(ownerId, moduleName) {", "third-party widgets lose summon/toggle/updateEntryInline"],
  ["shell/shell.qml", "? shell.pluginShellForBarEntry(cacheKey + \":\" + ownerId, moduleName) : null", "third-party widget shell facade (Bar.qml pluginShellFor)"],
  ["shell/services/PluginShellApi.qml", "function updateEntryInline(id, settings) {", "clock/power/tailscale inline state stops saving"],
  ["shell/shell.qml", "return shell.updateEntryInline(requestedId, settings)", "inline widget settings stop saving"],
  ["shell/services/PluginBarWidgetRegistryApi.qml", "property var widgets: ({})", "slots get no component; WidgetRepair never fires"],
  ["shell/services/PluginBarWidgetRegistryApi.qml", "property int revision: 0", "Preferences stops refreshing on rescan"],
  ["shell/services/PluginBarWidgetRegistryApi.qml", "function metadataFor(id) {", "first-party detection and widget names"],
  ["shell/shell.qml", "active: !shell.pluginReloading && shell.activeBarId !== shell.defaultBarId", "a plugin update no longer rebuilds the bar, so the restart notice (INTEG-160) never fires"],
  ["shell/shell.qml", "widgets: shell.publicBarWidgetSnapshot(),", "the stale copy WidgetRepair works around"],
  ["shell/shell.qml", "widgetApi.widgets = shell.publicBarWidgetSnapshot()", "WidgetRepair's refresh trigger"],
  ["shell/shell.qml", "metadata: JSON.parse(JSON.stringify(entry.metadata || {}))", "stale detection needs the {component, metadata} shape"],
  ["shell/shell.qml", "sourceDir: manifest.__sourceDir || \"\",", "WidgetRepair can't find a plugin's folder"],
  ["shell/shell.qml", "firstParty: !!manifest.__isFirstParty", "first-party widgets get the facade instead of the bar"],
  ["shell/shell.qml", "displayName: meta.displayName || manifest.name,", "widget names fall back to ids"],
  ["shell/services/PluginRegistry.qml", "var ep = manifest.entryPoints ? manifest.entryPoints[kind] : null", "WidgetRepair can't resolve entry QML (BarModel.js)"],
  ["shell/services/PluginRegistry.qml", ["if (value.indexOf(\"..\") !== -1) return false",
    "if (value.indexOf(\"..\") !== -1 || value.indexOf(\"\\\\\") !== -1) return false"], "BarModel.js isSafeEntryPoint copy drifts"],
  [["shell/services/PluginRegistry.qml", "shell/services/scan-plugins"], ["-name manifest.json -o -name '*.manifest.json'",
    "$e2 eq 'manifest.json' || $e2 =~ /\\.manifest\\.json$/"], "WidgetRepair misses sibling manifests"],
  ["shell/shell.qml", "api.barHidden = Qt.binding(function() { return shell.bar ? shell.bar.barHidden === true : false })", "bar-state facade reads Powerbar's barHidden"],
  ["shell/shell.qml", "api.barSize = Qt.binding(function() { return shell.bar ? Math.max(0, shell.bar.barSize || 0) : 0 })", "bar-state facade reads Powerbar's barSize"],
  ["shell/shell.qml", "api.fontFamily = Qt.binding(function() { return shell.bar ? String(shell.bar.fontFamily || \"\") : \"\" })", "bar-state facade reads Powerbar's fontFamily"],
  ["shell/shell.qml", "api.position = Qt.binding(function() { return shell.bar ? String(shell.bar.position || \"top\") : \"top\" })", "bar-state facade reads Powerbar's position"],
  ["shell/plugins/notifications/Service.qml", ["shell.bar && !shell.bar.barHidden ? Math.max(0, shell.bar.barSize)",
    "NotificationLogic.barClearance(shell ? shell.bar : null, screenName, defaultBarSize, Style.gapsOut)",
    "Delivery.barThickness(barRef, screenName, defaultBarSize)"], "notifications offset from the bar (barSize, then barSizeFor(screenName))"],
  ["shell/shell.qml", "shell.bar.summonBarWidget(id)", "`omarchy-shell shell summon` does nothing"],
  ["shell/shell.qml", "shell.bar.hideBarWidget(id)", "hide/toggle can't close a widget panel"],
  ["shell/shell.qml", "shell.bar.isBarWidgetOpen(id)", "toggle always opens"],
  ["shell/shell.qml", "if (m.kinds.indexOf(\"bar-widget\") === -1) return false", "summon routing through the bar"],
  ["shell/shell.qml", ["shell.bar.toggleTransparency()", "shell.bar.cycleBackground()"], "toggleBarTransparency answers no-bar"],
  ["shell/shell.qml", "shell.bar.debugBarGeometry()", "debug geometry IPC answers []"],
  ["shell/shell.qml", "shell.bar.panelWidgetIdAt(section, index)", "Super+Ctrl+1..9 panel keys stop"],
  ["shell/shell.qml", "function togglePanelAt(section: string, index: string): string {", "Super+Ctrl+1..9 panel keys stop"],
  ["shell/plugins/bar/Bar.qml", "if (\"bar\" in target) target.bar =", "the widget injection protocol Powerbar mirrors"],
  ["shell/Ui/qmldir", "PluginBarApi 1.0 PluginBarApi.qml", "third-party widgets get no bar"],
  ["shell/Ui/PluginBarApi.qml", "readonly property var foreignPopoutMarker: ({ foreign: true })", "foreign popouts not signalled (PluginApiSync)"],
  ["shell/Ui/WidgetButton.qml", "registeredBar.registerClickTarget(root)", "buttons stop registering click targets"],
  ["shell/Ui/WidgetButton.qml", ["property color foreground: bar ? bar.barForeground : Color.foreground",
    "property color foreground: bar ? bar.barForeground : Commons.Color.foreground"], "widget colours (barForeground)"],
  ["shell/Ui/BarWidget.qml", "? bar.moduleWidgets(moduleName) : [root]", "multi-monitor widget sync"],
  ["shell/Ui/Panel.qml", "return bar.switchPanelFrom(root, direction)", "left/right panel switching"],
  ["shell/plugins/bar/widgets/Indicators.qml", [
    "(bar && bar.centerSectionRevealHeld === true && bar.centerHoverRevealSuppressed !== true)",
    ["property bool indicatorAreaHovered: false", "property bool indicatorItemHovered: false",
      "property bool hoverRevealHeld: false", "objectName: \"hiddenBlockZone\""],
    ["property bool indicatorAreaHovered: false", "readonly property bool indicatorItemHovered: hoveredIndicatorItems.length > 0",
      "property bool hoverRevealHeld: false", "objectName: \"hiddenBlockZone\""]],
    "the indicators stop following the bar's centre reveal (IndicatorReveal): the fit leaves a gap or their hover zone covers a neighbour"],
  ["shell/plugins/panels/clock/Panel.qml", "root.bar.shell.updateEntryInline(root.moduleName, entry)", "clock inline state stops saving"],
  ["shell/Ui/KeyboardPanel.qml", "root.bar.targetBelongsToWindow(target, root.anchorWindow)", "outside-click detection"],
  ["shell/Ui/KeyboardPanel.qml", "bar.requestPopout(coordinatorKey)", "one popout at a time"],
  ["shell/Ui/KeyboardPanel.qml", "var last = bar && typeof bar.popoutCardFor === \"function\" ? bar.popoutCardFor(coordinatorKey) : null", "a panel taking over in the same zone opens fresh instead of morphing (Bar.qml popoutCardFor)"],
  ["shell/Ui/KeyboardPanel.qml", "bar.notePopoutCard({ screen: screen.name, x: cardTarget.x, y: cardTarget.y,", "a panel taking over in the same zone opens fresh instead of morphing (Bar.qml notePopoutCard)"],
  ["shell/Ui/KeyboardPanel.qml", "readonly property var coordinatorKey: owner || root", "slot panelOpen (highlight, reveal, keyboard mode)"],
  ["shell/Ui/PopupCard.qml", "if (open) bar.requestPopout(coordinatorKey)", "one popout at a time"],
  ["shell/Ui/Panel.qml", "function closeForPopoutSwitch() {", "panel switches animate as full closes"],
  ["shell/Ui/KeyboardPanel.qml", "readonly property point cardOrigin: {", "popup gap compensation; panels at the wrong distance"],
  ["shell/Ui/KeyboardPanel.qml", "readonly property real barH: anchorWindow ? anchorWindow.height : 0", "popup gap compensation"],
  ["shell/Ui/KeyboardPanel.qml", ["y = barH + gap", "y = barThickness + gap", "screenH - barThickness - drawnHeight - gap : barThickness + gap"], "popup gap compensation; panels open over the bar or off it"],
  ["shell/Ui/KeyboardPanel.qml", "readonly property var anchorWindow: anchorItem ? anchorItem.QsWindow.window : null", "popup gap compensation"],
  ["shell/Ui/KeyboardPanel.qml", "property int gap: Style.gapsOut", "panel offset (Powerbar binds gap)"],
  ["shell/Ui/KeyboardPanel.qml", "readonly property string barPos: bar ? bar.position : \"top\"", "popupStatus"],
  ["shell/Ui/KeyboardPanel.qml", "readonly property real screenW: screen ? screen.width : 0", "popupStatus"],
  ["shell/Ui/KeyboardPanel.qml", "property int contentWidth: Style.space(280)", "popupStatus"],
  ["shell/Ui/KeyboardPanel.qml", "property bool open: false", "popupStatus, panel state"],
  ["shell/plugins/panels/clock/BarWidget.qml", "readonly property bool opened:", "summon/hide/isOpen find no widget (findPanelWidget)"],
  ["shell/Ui/WidgetButton.qml", "readonly property real labelWidth:", "glyph capture, highlight sizing"],
  ["shell/Ui/WidgetButton.qml", "property real textRotation: 0", "glyph capture, highlight sizing"],
  ["shell/Ui/WidgetButton.qml", "readonly property real scaledVerticalPadding:", "vertical highlight sizing"],
  ["shell/Ui/BarIconButton.qml", "readonly property real glyphPaintedWidth:", "icon buttons not seen as kit buttons"],
  ["shell/Ui/BarIconButton.qml", "readonly property int glyphFontSize:", "glyph size lost"],
  ["shell/Ui/BarIconButton.qml", "property real opticalSize:", "circle highlight size"],
  ["shell/Ui/WidgetButton.qml", "signal pressed(int button)", "group and custom buttons go dead"],
  ["shell/Ui/WidgetButton.qml", "property bool keepSpace: false", "custom command modules fail to load"],
  ["shell/Ui/BorderSurface.qml", "property var borderSpec: Border.none()", "islands and overlays fail to load"],
  ["shell/Ui/ButtonGroup.qml", "signal changed(string value)", "Preferences choices go dead"],
  ["shell/Ui/Dropdown.qml", "property bool showLabel: true", "Preferences dropdowns fail to load"],
  ["shell/Ui/TextField.qml", "property real verticalPadding: Style.spacing.inputPaddingY", "group text fields fail to load"],
  ["shell/Ui/Toggle.qml", "property real titleSize: Style.font.subtitle", "Preferences toggles fail to load"],
  ["shell/Ui/ToggleSwitch.qml", "property bool cursorRing: interactive", "tile switches fail to load"],
  ["shell/Ui/ToggleSwitch.qml", "signal toggled()", "tile switches go dead"],
  ["shell/Commons/Util.qml", "function canonicalWidgetId(id) {", "widget id matching"],
  ["shell/Commons/Util.qml", "function normalizeLayout(layout) {", "layout not parsed"],
  ["shell/Commons/Util.qml", "function isPlainObject(value) {", "config guards"],
  ["shell/Commons/Util.qml", "function parseModuleJson(raw) {", "custom command modules show nothing"],
  ["shell/Commons/Util.qml", "function fileUrl(path) {", "custom QML modules fail to load"],
  ["shell/Commons/Util.qml", "function clamp(value, min, max) {", "bar-move maths"],
  ["shell/Commons/Util.qml", ["Quickshell.execDetached([\"bash\", \"-lc\", command])",
    "Quickshell.execDetached(childEnvPrefix().concat([\"bash\", \"-lc\", command]))"], "bar.run: toggles, custom onClick"],
  ["shell/Commons/Border.qml", "function surfaceSpec(section, token, fallbackColor, fallbackWidth, alphaKey) {", "island and tooltip borders"],
  ["shell/Commons/Border.qml", "function controlSpec(state, foreground, accent, urgent) {", "focus rings"],
  ["shell/Commons/Border.qml", "function flat(color, width) {", "outlines"],
  ["shell/Commons/Border.qml", "function withWidth(spec, width) {", "slider grooves in Preferences"],
  ["shell/Commons/Border.qml", "function none() {", "flat style"],
  ["shell/Commons/Border.qml", "function top(spec) { return spec && spec.widths ? spec.widths.top : 0 }", "`settings` border width"],
  ["bin/omarchy-shell", "qs ipc -n -p \"$OMARCHY_PATH/shell\" call -- \"$@\"", "the whole `omarchy-shell powerbar` CLI"],
  ["bin/omarchy-shell", "if [[ $1 == \"shell\" && ( $2 == \"summon\" || $2 == \"toggle\" ) ]] && (( $# == 3 )); then", "widget shortcuts would need the {} argument"],
  ["shell/shell.qml", "function toggle(id: string, payloadJson: string): void {", "widget shortcuts do nothing"],
  ["bin/omarchy-toggle-bar", "omarchy-toggle bar-off \"${1:-toggle}\"", "CLI show/hide"],
  ["bin/omarchy-toggle-bar", "omarchy-shell -q omarchy.bar syncHidden", "the bar can stay off-screen"],
  ["bin/omarchy-toggle", "FLAG=\"$HOME/.local/state/omarchy/toggles/$FLAG_NAME\"", "barOffFlag never changes"],
  ["bin/omarchy-bar-text-color", "background_color=${4:-}", "transparent-bar text colour"],
  ["bin/omarchy-bar", ["commit \"$NORMALIZE | .bar.transparent = (.bar.transparent != true)\"",
    ["commit \"$NORMALIZE | .bar.background = \\$background | del(.bar.transparent)\"", "  sync-glass)", "if (( $# == 0 )); then\n    current_background"]],
    "the bar background keys moved (transparent, then background with glassy: Bar.qml setBackground, syncGlass)"],
  ["bin/omarchy-bar", "commit \"$NORMALIZE | .bar.position = \\$position\" --arg position \"$position\"", "the bar.position key moved"],
  ["bin/omarchy-bar", "commit \"$NORMALIZE | .bar.id = \\$plugin\" --arg plugin \"$plugin\"", "how Powerbar becomes the active bar"],
  [THEME_SET, ["echo \"$THEME_NAME\" >\"$HOME/.local/state/omarchy/current/theme.name\"",
    ["CURRENT_THEME_NAME_PATH=\"$HOME/.local/state/omarchy/current/theme.name\"", "echo \"$THEME_NAME\" >\"$CURRENT_THEME_NAME_PATH\""],
    CORE_STATE.concat("theme.name")], "per-theme appearance scopes"],
  [THEME_SET, ["CURRENT_THEME_PATH=\"$HOME/.local/state/omarchy/current/theme\"", CORE_STATE], "theme powerbar.toml not read"],
  [THEME_SET, ["CURRENT_BACKGROUND_LINK=\"$HOME/.local/state/omarchy/current/background\"", CORE_STATE], "Preferences wallpaper blank"],
  [THEME_SET, ["OMARCHY_THEMES_PATH=\"$OMARCHY_PATH/themes\"", CORE_THEMES], "theme pruning skipped"],
  [THEME_SET, ["USER_THEMES_PATH=\"$HOME/.config/omarchy/themes\"", CORE_THEMES], "theme pruning skipped"],
  ["shell/plugins/emojis/emojis.json", "[{\"e\":\"", "icon picker emoji tab empty"],
  ["shell/plugins/menu/BarWidget.qml", ["fontFamily: \"omarchy\"",
    "fontFamily: root.themeMark ? Style.bar.iconFamily : \"omarchy\""], "Omarchy logo glyphs (OmarchyIcons.js)"],
  ["default/hypr/bindings/utilities.lua", "o.bind_toggle(\"SUPER + SHIFT + SPACE\", \"Toggle top bar\", \"bar\")", "held-key reveal falls back to any modifier"],
  ["default/hypr/helpers.lua", "o.bind(keys, description, \"omarchy-toggle-\" .. toggle, options)", "held-key reveal falls back to any modifier"],
  ["default/hypr/helpers.lua", "function o.bind(keys, description, dispatcher, options)", "the shortcut block fails to load and rolls back"],
  ["config/hypr/hyprland.lua", "require(\"hypr.bindings\")", "the shortcut block in bindings.lua never loads"],
  ["default/hypr/bindings/utilities.lua", ["o.bind(\"SUPER + CTRL + A\", \"Audio\", \"omarchy-shell shell toggle omarchy.audio\")",
    "o.bind(\"SUPER + CTRL + A\", \"Audio\", { panel = \"omarchy.audio\" })"], "Omarchy's widget shortcuts not read (ShortcutModel.parseDefaults)"],
  ["default/hypr/bindings/utilities.lua", "for panel = 1, 9 do", "positional panel shortcuts not read"],
  ["default/hypr/bindings/utilities.lua", "\"SUPER + CTRL + code:\" .. tostring(panel + 9),", "positional panel shortcuts not read"],
  ["default/hypr/bindings/utilities.lua", ["\"omarchy-shell -q shell togglePanelAt right \" .. panel", "{ panel_at = \"right:\" .. panel }"], "positional panel shortcuts not read"],
  ["default/hypr/bindings/utilities.lua", "hl.dsp.exec_cmd(", "binds written with exec_cmd not parsed"],
  ["config/omarchy/shell.json", ["\"centerAnchor\": \"omarchy.clock\",", "\"centerEnd\": ["], "default anchor (its key, or the centre sections SectionsModel folds)"],
  ["shell/Commons/Util.qml", ["readonly property var barSections: [\"left\", \"centerBegin\", \"center\", \"centerEnd\", \"right\", \"tray\"]",
    "function normalizeLayout(layout) {"], "Omarchy's layout sections differ from the six SectionsModel folds"],
  ["shell/plugins/bar/BarModel.js", "if (settings.exec) return \"command\"", "custom module schema (BarModel.js)"],
  ["shell/plugins/panels/clock/manifest.json", "\"id\": \"omarchy.clock\",", "clock quiet-activity exemption"],
  ["shell/plugins/bar/widgets/Tray.manifest.json", "\"id\": \"omarchy.tray\",", "tray special case"],
  ["shell/plugins/bar/widgets/Tray.qml", "readonly property var hiddenIds: settings.hidden instanceof Array ? settings.hidden : []", "tray icons moved onto the bar show in the tray too (TrayItemsModel.moveOut)"],
  ["shell/plugins/bar/widgets/Tray.qml", "if (hiddenIds.indexOf(iid) !== -1) return \"hidden\"", "tray icons moved onto the bar show in the tray too (hidden by tray id)"],
  ["shell/plugins/bar/widgets/TrayModel.js", "if (itemNamed(item, \"localsend\")) return true", "In the tray shelf lists icons the tray never draws (TrayItemsModel.ownedByOmarchy)"],
  ["shell/plugins/bar/widgets/Indicators.manifest.json", "\"id\": \"omarchy.indicators\",", "centre-reveal special case"],
  ["shell/plugins/bar/Bar.qml", "WlrLayershell.namespace: \"omarchy-bar-drag-ghost\"", "drag ghost namespace Powerbar reuses"],
  ["shell/plugins/bar/Bar.qml", "WlrLayershell.namespace: \"omarchy-bar-move-ghost\"", "move ghost namespace Powerbar reuses"],
  ["shell/plugins/background/Background.qml", "WlrLayershell.namespace: \"omarchy-background\"", "keyboard mode's passive layers (BarKeys)"],
  ["shell/plugins/notifications/Service.qml", "WlrLayershell.namespace: \"omarchy-notifications\"", "keyboard mode's passive layers (BarKeys)"],
  ["shell/plugins/osd/Osd.qml", "WlrLayershell.namespace: \"omarchy-osd\"", "keyboard mode's passive layers (BarKeys)"],
  ["shell/Ui/KeyboardPanel.qml", "WlrLayershell.namespace: \"omarchy-keyboard-panel-dismiss\"", "keyboard mode's passive layers (BarKeys)"],
  ["shell/plugins/lock/Service.qml", "WlrLayershell.namespace: \"omarchy-lock-preview\"", "keyboard mode's passive layers (BarKeys)"],
]

// qs.Ui types Powerbar instantiates, and qs.Commons singletons it imports.
// REQUIRED: the required properties each one declares at its root today. One
// Omarchy adds fails every place Powerbar creates the type without it.
const UI_TYPES = ["BorderSurface", "ButtonGroup", "Dropdown", "PanelSectionHeader", "PluginBarApi",
  "TextField", "Toggle", "ToggleSwitch", "WidgetButton"]
const COMMONS = ["Border", "Color", "Style", "Util"]
const REQUIRED = { PluginBarApi: ["pluginId", "moduleName"] }
// Facade members Powerbar leaves at their defaults, and why.
const FACADE_UNFILLED = {
  traySectionDragActive: "Omarchy's tray section; Powerbar has none, so it stays false",
  traySectionPopoutOpen: "Omarchy's tray section; Powerbar has none, so it stays false",
  _popoutAlignOf: "Omarchy's bar pins an end section's panels to the screen's edge; Powerbar's stay centred under their icon",
  popoutAlignOf: "as _popoutAlignOf",
}
// Facade members Powerbar fills only on an Omarchy whose facade has them
// (Bar.qml checks first): older ones, and those since r9881.
const FACADE_LEGACY = ["centerSectionRevealHeld", "_centerHoverRevealSuppressed", "_setCenterHoverRevealSuppressed",
  "barHidden", "sessionLocked"]
// Facade members only a facade has: Powerbar's own bar, handed to Omarchy's
// widgets, needs no copy of them.
const FACADE_ONLY = ["pluginId", "moduleName", "foreignPopoutMarker"]

const ROOT = path.resolve(__dirname, "..")
const OMARCHY = path.resolve(process.argv[2] || process.env.OMARCHY_PATH || "/usr/share/omarchy")
const failures = []
const files = new Map()
function read(rel) {
  if (!files.has(rel)) {
    try { files.set(rel, fs.readFileSync(path.resolve(OMARCHY, rel), "utf8")) } catch (e) { files.set(rel, null) }
  }
  return files.get(rel)
}
function drift(rel, what, breaks) { failures.push(`contract drift: ${rel}: ${what}\n    breaks: ${breaks}`) }

// 1. Literal lines. A check may list alternatives, oldest Omarchy first, that
// Powerbar handles alike: one holding is enough. An alternative that is itself
// a list needs every line in it.
// A line that moved to another file names both: either may hold it.
for (const [where, literal, breaks] of CONTRACT) {
  const places = Array.isArray(where) ? where : [where]
  const rel = places.join(" or ")
  const text = places.some((p) => read(p) !== null) ? places.map((p) => read(p) || "").join("\n") : null
  const options = (Array.isArray(literal) ? literal : [literal]).map((o) => (Array.isArray(o) ? o : [o]))
  if (text === null) drift(rel, "the file is gone", breaks)
  else if (!options.some((lines) => lines.every((l) => text.includes(l))))
    drift(rel, options.map((lines) => lines.join(" + ")).join("\n    or: "), breaks)
}

// 2. Theme tokens used by Powerbar's own (loaded) files.
const own = fs.readdirSync(ROOT).filter((f) => /\.(qml|js)$/.test(f)).map((f) => [f, fs.readFileSync(path.join(ROOT, f), "utf8")])
function tokens(pattern) {
  const found = new Map()
  for (const [file, text] of own) for (const m of text.matchAll(pattern)) if (!found.has(m[1])) found.set(m[1], file)
  return found
}
// A segment is declared as a property, a function or a key of an object value.
function declared(text, name) {
  return new RegExp(`(property\\s+[\\w.<>]+\\s+${name}\\b|function\\s+${name}\\s*\\(|\\b${name}\\s*:)`).test(text)
}
function checkTokens(prefix, rel, found) {
  const text = read(rel)
  if (text === null) { drift(rel, "the file is gone", `every ${prefix}* token`); return 0 }
  for (const [token, file] of found) {
    // Colour channels (.r .g .b .a) belong to the colour value, not Omarchy.
    const segments = token.split(".").filter((s) => !/^[rgba]$/.test(s))
    const missing = segments.find((s) => !declared(text, s))
    if (missing) drift(rel, `${prefix}${token} (no "${missing}")`, `used in ${file}`)
  }
  return found.size
}
const styleCount = checkTokens("Style.", "shell/Commons/Style.qml", tokens(/(?<![\w.])Style\.([A-Za-z_][\w.]*\w)/g))
const colorCount = checkTokens("Commons.Color.", "shell/Commons/Color.qml", tokens(/Commons\.Color\.([A-Za-z_][\w.]*\w)/g))

// 3. Registered types, and collisions with Powerbar's own top-level *.qml files.
const commonsDir = read("shell/Commons/qmldir") || ""
for (const name of COMMONS) if (!new RegExp(`^singleton ${name} `, "m").test(commonsDir)) drift("shell/Commons/qmldir", `singleton ${name}`, `import qs.Commons (${name})`)
const uiDir = read("shell/Ui/qmldir") || ""
for (const name of UI_TYPES) if (!new RegExp(`^${name} `, "m").test(uiDir)) drift("shell/Ui/qmldir", `${name} 1.0 ${name}.qml`, `qs.Ui ${name} in Powerbar`)
function registeredTypes(text) {
  return [...new Set([...text.matchAll(/^(?:singleton\s+)?([A-Z]\w*)\s+\S+/gm)].map((m) => m[1]))]
}
const ownQmlTypes = new Set(own.map(([f]) => f).filter((f) => f.endsWith(".qml")).map((f) => f.slice(0, -4)))
let collisionChecks = 0
for (const [rel, mod, dirText] of [
  ["shell/Ui/qmldir", "qs.Ui", uiDir],
  ["shell/Commons/qmldir", "qs.Commons", commonsDir],
]) {
  for (const name of registeredTypes(dirText)) {
    collisionChecks++
    if (ownQmlTypes.has(name))
      drift(rel, `${name} shadows Powerbar's ${name}.qml`, `every Powerbar file that imports ${mod} resolves ${name} to Omarchy's type instead of ${name}.qml`)
  }
}

// 4. Additions in the surfaces Powerbar mirrors.
// A QML file's root members, one per declaration at the root object's depth.
function rootMembers(text) {
  const members = []
  let depth = 0
  for (const raw of text.split("\n")) {
    const line = raw.replace(/\/\/.*$/, "").replace(/"(?:[^"\\]|\\.)*"/g, '""')
    if (depth === 1) {
      const m = line.match(/^\s*(required\s+|readonly\s+)?property\s+\S+\s+(\w+)/)
      const f = line.match(/^\s*function\s+(\w+)\s*\(/)
      if (m) members.push({ kind: m[1] ? m[1].trim() : "property", name: m[2], callback: /^\s*property\s+var\s+_\w+\s*:\s*null\b/.test(line) })
      else if (f) members.push({ kind: "function", name: f[1] })
    }
    for (const c of line) { if (c === "{") depth++; else if (c === "}") depth-- }
  }
  return members
}
const ownBar = fs.readFileSync(path.join(ROOT, "Bar.qml"), "utf8")
const ownSync = fs.readFileSync(path.join(ROOT, "PluginApiSync.qml"), "utf8")
let mirrored = 0
for (const [type, pinned] of Object.entries(Object.assign(Object.fromEntries(UI_TYPES.map((t) => [t, []])), REQUIRED))) {
  const rel = `shell/Ui/${type}.qml`, text = read(rel)
  if (text === null) continue
  const required = rootMembers(text).filter((m) => m.kind === "required").map((m) => m.name)
  for (const name of required) if (!pinned.includes(name))
    drift(rel, `a new required property ${name}`, `every ${type} Powerbar creates fails to load until it sets ${name}`)
  mirrored++
}
const facadeRel = "shell/Ui/PluginBarApi.qml", facadeText = read(facadeRel)
if (facadeText !== null) {
  const members = rootMembers(facadeText), names = members.map((m) => m.name)
  const start = ownBar.indexOf("pluginBarApiComponent.createObject(null, {")
  const block = start < 0 ? "" : ownBar.slice(start, ownBar.indexOf("\n    })", start))
  const created = [...block.matchAll(/^\s{6}(\w+):/gm)].map((m) => m[1])
  const assigned = [...(ownBar + ownSync).matchAll(/\b(?:api|apis\[\w+\]|pluginBarApis\[\w+\])\.(\w+)\s*=(?!=)/g)].map((m) => m[1])
  const filled = new Set(created.concat(assigned))
  for (const m of members) {
    mirrored++
    if (m.kind === "required" && !created.includes(m.name))
      drift(facadeRel, `required property ${m.name}`, "Bar.qml pluginBarApiFor does not set it: no third-party widget gets a bar")
    else if (m.callback && !filled.has(m.name) && !FACADE_UNFILLED[m.name])
      drift(facadeRel, `callback ${m.name}`, `Bar.qml pluginBarApiFor does not fill it: what it backs does nothing for third-party widgets`)
    else if (m.kind === "property" && !m.callback && !filled.has(m.name) && !FACADE_UNFILLED[m.name])
      drift(facadeRel, `property ${m.name}`, "Bar.qml bindPluginBarApi or PluginApiSync never sets it: third-party widgets read its default")
    if (m.kind === "required" || m.name.startsWith("_") || FACADE_ONLY.includes(m.name) || FACADE_UNFILLED[m.name]) continue
    const own = m.kind === "function" ? new RegExp(`^  function ${m.name}\\s*\\(`, "m") : new RegExp(`^  (readonly )?property \\S+ ${m.name}\\b`, "m")
    if (!own.test(ownBar)) drift(facadeRel, `${m.kind === "function" ? "function" : "property"} ${m.name}`, `Powerbar's bar (Bar.qml) has no ${m.name} for Omarchy's own widgets`)
  }
  for (const name of filled) if (!names.includes(name) && !FACADE_LEGACY.includes(name))
    drift(facadeRel, `no ${name}`, `Bar.qml or PluginApiSync.qml still fills ${name}: remove it, or the facade's replacement takes its place`)
}

// 5. What Powerbar reads outside the shell's files.
function loadModel(file) { return require(path.join(ROOT, "tests", "load.cjs"))(file) }
const cutoutsRel = "shell/plugins/bar/Bar.qml"
const omarchyCutouts = ((read(cutoutsRel) || "").match(/path:\s*"([^"]*cutouts[^"]*)"/) || [])[1]
const ownCutouts = (ownBar.match(/"([^"]*display-cutouts\.json)"/) || [])[1]
if (!omarchyCutouts) drift(cutoutsRel, "path: \"…cutouts…\"", "notch screens: where Omarchy's bar reads the display cutouts is unknown")
else if (omarchyCutouts !== ownCutouts) drift(cutoutsRel, `path: "${ownCutouts}"`, `Omarchy reads the cutouts from ${omarchyCutouts}; Powerbar's Bar.qml cutouts path no longer matches`)
else if (fs.existsSync(omarchyCutouts)) {
  const text = fs.readFileSync(omarchyCutouts, "utf8")
  const listed = (() => { try { return (JSON.parse(text).panels || []).length } catch (e) { return -1 } })()
  if (listed !== loadModel("NotchModel.js").parseCutouts(text).length)
    drift(omarchyCutouts, "{ \"panels\": [ { connector, width, height, top } ] }", "NotchModel.parseCutouts drops panels the file lists: notch screens go unseen")
}
const hyprland = process.env.HYPRLAND_BIN || "/usr/bin/Hyprland"
let bindsFormat = ""
try {
  const bin = fs.readFileSync(hyprland), at = bin.indexOf("\tmodmask: {}")
  if (at >= 0) bindsFormat = bin.subarray(bin.lastIndexOf(0, at) + 1, bin.indexOf(0, at)).toString("latin1")
} catch (e) {}
if (!bindsFormat) drift(hyprland, "\"\\tmodmask: {}\" in the `hyprctl binds` text", "the binds' text format is unknown: shortcut clashes and live state (ShortcutModel.parseBinds)")
else {
  const sample = { modmask: "64", key: "B", description: "Sample bind", submap: "" }
  const block = bindsFormat.replace(/(\w+): \{\}/g, (all, field) => `${field}: ${field in sample ? sample[field] : "0"}`).replace(/\{\}/g, "0")
  const parsed = loadModel("ShortcutModel.js").parseBinds(block + block)
  const want = { keys: "SUPER + B", mask: 64, key: "B", description: "Sample bind", submap: "" }
  if (parsed.length !== 2 || JSON.stringify(parsed[0]) !== JSON.stringify(want))
    drift(hyprland, JSON.stringify(bindsFormat), "ShortcutModel.parseBinds no longer reads `hyprctl binds`: shortcut clashes and live state")
}

let version = ""
try { version = fs.readFileSync(path.join(OMARCHY, "version"), "utf8").trim() } catch (e) {}
const total = CONTRACT.length + styleCount + colorCount + COMMONS.length + UI_TYPES.length + collisionChecks + mirrored + 2
if (failures.length) {
  console.log(failures.join("\n"))
  console.log(`omarchy contract: ${failures.length} of ${total} checks drifted (Omarchy ${version || "?"} at ${OMARCHY})`)
  process.exit(1)
}
console.log(`omarchy contract: all ${total} checks hold (Omarchy ${version || "?"} at ${OMARCHY}; ${CONTRACT.length} lines, ${styleCount} Style and ${colorCount} Color tokens, ${collisionChecks} type collisions, ${mirrored} mirrored members, cutouts and binds)`)
