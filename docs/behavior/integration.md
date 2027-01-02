# Integration behaviors

How Powerbar meets the Omarchy shell: manifest, startup, `shell.json` keys,
config healing, the registry heal, compatibility with Omarchy's own bar
commands, the whole `omarchy-shell powerbar` command line (IPC), and several
monitors. Observable through the screen, `~/.config/omarchy/shell.json`, and
command output. Removed IDs (internal plumbing with nothing to observe) are
not reused.

**Sources:** Bar.qml (IpcHandler `powerbar` at 561, `omarchy.bar` at 2906;
`healEdit`, `heal`, `checkRegistry`), HealModel.js, ConfigStore.qml,
BarCli.qml, CliModel.js, BarModel.js `options()`, ManagedModel.js
`healVisibility()`, AppearanceModel.js, GroupsModel.js, manifest.json,
tests/cli.test.cjs, tests/qml/tst_BarCli.qml (the CLI's answers, INTEG-119 to INTEG-140); stock `/usr/share/omarchy/bin/omarchy-bar`,
`omarchy-toggle-bar`, `omarchy-shell-config`.

## Plugin manifest

- **INTEG-1** `manifest.json` declares `schemaVersion: 1`, `id: "p0werj0int.powerbar"`, `name: "Powerbar"`, `version: "0.11.0"`, author `p0werj0int`, license `MIT`, description `A replacement bar for Omarchy with drawers, in-bar expansion, notch support, configurable visibility, a sophisticated keyboard mode, autohide and a polished Preferences window.`, `kinds: ["bar"]`, `entryPoints.bar: "Bar.qml"`.
- **INTEG-2** The manifest declares `omarchy.clonedFrom: "omarchy.bar"`.

## Startup

- **INTEG-3** The bar draws from the `bar:` subtree of `~/.config/omarchy/shell.json`, which the host injects as `barConfig` on every reload; Powerbar changes the file only through the host's `mutateShellConfig` (INTEG-101..103). Until injected, `barConfig` is `{}`.
- **INTEG-4** If `barConfig` is not a plain object the bar uses `{position: "top", transparent: false, layout: {left: [], centerBegin: [], center: [], centerEnd: [], right: []}}`. Code: `fallbackBarConfig`.
- **INTEG-5** On load `applyBarConfig()` runs and the registry check timer starts (INTEG-29). Code: `Component.onCompleted`.
- **INTEG-6** Command and QML widgets are given `bar`, `moduleName` and `settings` (INTEG-95).
- **INTEG-65** One bar window per screen in `Quickshell.screens`; each has its own keyboard handler and drawer. Code: `Variants { model: Quickshell.screens }`.

## shell.json keys

Defaults are what a config that never set the key gets (`BarModel.options()`,
`AppearanceModel.ranges`, `ManagedModel.seconds()` calls). Nothing here is
written back by merely starting Powerbar. Each key also has a CLI setting
name (INTEG-121).

- **INTEG-9** `bar.position` is `top`, `bottom`, `left` or `right`; anything else is read as `top`. Default `top`. Code: `normalizePosition`.
- **INTEG-10** `bar.background: "none"` (Omarchy's own key; `bar.transparent: true` on an Omarchy from before glassy) clears the bar's surface in every style and Theme text takes the wallpaper-derived colour Omarchy computes; drawers keep their surface; an auto-hiding bar keeps its readable minimum (see appearance.md). `glassy` draws a see-through, blurred surface (appearance.md LOOK-141). Default `opaque`.
- **INTEG-11** `bar.centerAnchor` is read once, as the center box (layout-zones.md ZONE-91), and Powerbar writes it only for an Omarchy without the center's sections (ZONE-93).
- **INTEG-12** `bar.layout` has `left`, `center`, `right` arrays; a missing or non-array zone is treated as empty. Omarchy's six sections are read the same way (INTEG-152).
- **INTEG-13** `bar.powerbarAutoHide` (bool, default `false`) auto-hides the bar.
- **INTEG-14** `bar.powerbarAutoHideActivity` (bool, default `true`; only `false` turns it off) lets activity reveal an auto-hidden bar.
- **INTEG-15** `bar.powerbarOnDemand` is `drawer`, `inline` or `menu` (only those exact strings select inline or menu; default `drawer`).
- **INTEG-16** `bar.powerbarManagedRevealSeconds`: how long an activity reveal lasts, default 2.5 s, clamped 1 to 60 (non-numbers give the default). Behavior in on-demand-drawers.md.
- **INTEG-17** `bar.powerbarManagedEntryGraceSeconds`: default 1 s, clamped 1 to 15.
- **INTEG-18** `bar.powerbarManagedExitGraceSeconds`: default 1 s, clamped 1 to 15 (also the inline collapse delay).
- **INTEG-19** `bar.powerbarKeyLegend` (bool, default `true`; only `false` hides it) shows the key legend in the keyboard mode.
- **INTEG-20** `bar.powerbarDotsBadge` (bool, default `true`; only `false` hides) shows badges on the zone dots.
- **INTEG-21** `bar.powerbarAnimations` (bool, default `true`; only `false` turns animations off). Omarchy's own switch turns them off too: with Hyprland's animations off (`omarchy toggle animations`, Omarchy's `Style.reduceMotion`) Powerbar does not animate whatever this says, and the Behavior page's Animations row keeps showing this option with a caption that says why nothing moves (PREFS-135). Code: Bar.qml systemMotion, animationsEnabled. `bar.powerbarPreferencesTilt` (bool, default `true`; only `false` lays Preferences' pages flat, PREFS-99).
- **INTEG-22** `bar.powerbarLargeBar` (bool, default `false`) makes the bar thicker by `2 x Style.space(6)` over the theme's size. Code: `barSizeFor`.
- **INTEG-23** `bar.powerbarSpacingMode` is `slots` or `gaps` (only the exact string `gaps` selects gaps; default `slots`).
- **INTEG-24** `bar.powerbarSpacing`: number 0 to 16 in steps of 1, default 4, clamped. Code: `AppearanceModel.ranges.spacing`.
- **INTEG-25** `bar.powerbarAppearance` holds shape/surface/shadow values per scope and theme (appearance.md); absent means the theme's own.
- **INTEG-26** `bar.powerbarGroups` holds the groups (groups.md); members no longer in the layout are dropped (INTEG-40).
- **INTEG-109** `bar.powerbarStyle` is `flat`, `floating` or `islands`; absent: `islands` if the older `powerbarIslands` is `true`, else `flat`. Choosing a style removes `powerbarIslands`.
- **INTEG-110** `bar.powerbarReadableOverlay` (bool, default `true`; only `false` turns it off).
- **INTEG-111** `bar.powerbarVisibilityDefault: "shown"` is the marker for a config on the current visibility rule (INTEG-112). A widget entry's `powerbarVisibility` is `shown`, `managed` or `hidden`.
- **INTEG-146** `bar.powerbarFrameLog` (bool, default `false`; only `true` turns it on; not in Preferences) writes the bar's event timeline and the frame timing of its motions to the shell log, applied live, for debugging with an agent. `PB-EV t=<ms> <kind> <detail>` lines name what happened: `key`, `keys` (on/off), `cursor`, `card` (show/move/hide with the target and its first line), `hover`, `center-hover`, `dots`, `ask` (the inline request), `inline` (open/close, `giveway`), `drawer` (open/close with the reason, aside/back), `strip` (out/away), `peek`, `drag`, `settle`, `barmove`, `popout`, `folded` (the zone-fit report), `position`, `hidden`, `config` (a config delivered), `framelog`, `startup dt=<ms> in=<run>` when a run's first frame comes over 25 ms after the motion that started it, and `longframe dt=<ms> in=<run>` for any later frame interval over 25 ms. A motion (strip, inline, drawer, card show, keys on, drag, settle, bar move) arms a frame run for its nominal time plus 100 ms; motions starting meanwhile join it, and when it ends one `PB-FT anim=<labels> startup=MS frames=N nominal=MS wall=MS mean=MS p95=MS max=MS long=N` line sums it up (labels joined with `+`). `startup` is the time from the first motion to the first frame: the work the event set off and the first paint of what it changed. `frames`, `mean`, `p95`, `max` and `long` count only the frames after it, during the motion, so `long` counts stutters, not start-up delay; a motion joining a run already moving adds no start-up, and a stall there counts as a long frame. `wall` runs from the first motion to the last frame. A motion's nominal time is the duration its animation runs (MotionModel.js: the strip, a drawer, an inline expansion, the key strip's fade for keys on; the drag's make-way time); a card showing and the bar-move ghost have no animation of their own and are watched for 160 and 200 ms (FrameLogModel.js). Nothing is measured or logged while off. Code: FrameLog.qml, FrameLogModel.js, Bar.qml `ev()`.

## Config healing

- **INTEG-158** Every config the host delivers is healed before the bar shows it: what Powerbar writes back into it (INTEG-113, 114, 35, 36, 40, 148, ZONE-92, KEYS-84) is decided at once, on the config the bar would show (the delivered one with any queued edits on top), and queued as one edit, so the bar shows the healed config at once and shell.json has it after the next write, which waits like every other (INTEG-101, INTEG-149). A healed config delivered back heals to nothing. New instance ids are decided with the heal, so the ids the bar shows are the ids written, whatever the host delivers meanwhile; an entry another writer changed since keeps that writer's keys, and one no longer where the heal found it is left to the next heal. A config the bar cannot write (INTEG-144) is shown as delivered and healed once it can be (the shell's handle arrives, the theme changes). A config the bar shows itself is not healed: its queued edits, or after a failed write the host's config again (INTEG-103), so a refused write is not tried again. Code: HealModel.js `heal`, `apply`; ConfigStore.qml `delivered()`, `heal`; Bar.qml `healEdit`, `heal`.
- **INTEG-112** A widget with no saved `powerbarVisibility` is On the bar, third-party widgets included (as on Omarchy's bar); a widget whose registry entry is not loaded yet is "pending" and the Powerbar CLI reports it as `shown`. Code: `ManagedModel.mode`; `BarCli.liveMode`.
- **INTEG-113** One-time heal (`healVisibility`), written in the same config write that first assigns `powerbarInstance` ids: on a config Powerbar already ran on (any `powerbar*` bar key, or any entry with `powerbarInstance`) that has no `powerbarVisibilityDefault: "shown"`, each entry that is not from Omarchy (command or QML module, or a plugin whose registry metadata is not first-party, or by id not starting `omarchy.` while the registry has not loaded it) and has no saved `powerbarVisibility` gets `"managed"`, so it stays On demand as before; then the marker `powerbarVisibilityDefault: "shown"` is written. A fresh config (no `powerbar*` key, no instance id) gets only the marker; a marked config is left alone. Code: `HealModel.heal`, `ManagedModel.healVisibility`.
- **INTEG-114** Every layout entry gets a unique `powerbarInstance` key (`pw-<time>-<random>`); entries with a missing or duplicated key are re-keyed in one write (the heal, INTEG-158). Code: `HealModel.heal`, `assignInstances`.
- **INTEG-115** A widget with nothing to show (no updates, Bluetooth off, empty tray) hides, as on Omarchy's bar, unless it was put On the bar by choice (explicit `powerbarVisibility: "shown"`) or is On demand, where it keeps a fallback icon. Code: `ManagedModel.placeholder`.
- **INTEG-33** When the theme name changes (`~/.local/state/omarchy/current/theme.name`), the shown config is healed again (Bar.qml `heal()`).
- **INTEG-34** The heal moves earlier versions' appearance keys only when the bar can write config, the theme name is known, and `AppearanceModel.legacyPresent(barConfig)` is true (any of `powerbarForeground`, `powerbar[Main]IslandRounding/IslandBorders/IslandBorderWidth/Blur/BackgroundOpacity/Shadow/ShadowSize/ShadowOpacity`, `powerbarMainReadableOverlay`, `powerbarExtendedReadableOverlay`).
- **INTEG-35** When it runs, those flat keys are removed and their values move into `powerbarAppearance` as the current theme's own values; other themes start on Theme. Code: `AppearanceModel.migrate`.
- **INTEG-36** The heal after a theme listing removes `powerbarAppearance.themes.<name>` entries for themes not installed (not in `$OMARCHY_PATH/themes` or `~/.config/omarchy/themes`, and not the current theme); empty containers go too. It does nothing until both folders were listed, so a partial list never prunes, and it prunes only from a fresh listing: when a config change makes the last list look stale, both folders are listed again first, so a theme installed since startup keeps its values.
- **INTEG-37** Every `barConfig` that arrives with legacy keys is healed of them too (INTEG-158); **INTEG-38** themes are pruned when the list is read, and a `barConfig` that arrives naming a theme the last list does not have gets both folders listed again first. Code: Bar.qml `installedThemesProc`, `themesLater`; `HealModel.heal`.
- **INTEG-40** When a `barConfig` arrives and a group lists a member (instance key) not in the layout (widget uninstalled), the heal (INTEG-158) writes `powerbarGroups` back without those members, each group as Powerbar reads it. The members are the ones missing from the config the bar would show (queued edits included) when the heal is decided; only those go, so a member whose entry another writer stripped of its key since stays for the heal that puts the key back (INTEG-148). Not while the bar cannot write. `group:`-prefixed members are not dangling. Nothing asks the user. Code: `GroupsModel.danglingMembers`, `pruneMembers`; `HealModel.heal`.

## Widget repair

- **INTEG-27** Omarchy hands a full bar a copy of its widget registry. A copy taken while the shell reloads its widgets (a bar switch, a first install) can list widgets whose component is already destroyed. Whether it does depends on when the JavaScript garbage collector runs: in a box with a real user's plugins, 3 switches came through whole, and with a collection forced every 2 s each of six switches lost 35 of 39. Nothing refreshes the copy until the shell registers another widget; until then those widgets are placeholders.
- **INTEG-28** A widget is stale when it is on the bar and the registry lists it without a component. Omarchy (since r9881) lists every widget that shell.json does not place that way; those are left uncompiled. Code: `BarModel.staleWidgetIds`.
- **INTEG-29** Each time the bar is handed a registry, each time its `widgets` change and each time the bar's widgets do (`placedWidgetIds`), `WidgetRepair.sync()` runs at once: no timer, no shell rescan, no limit.
- **INTEG-30** A stale widget is loaded from its own plugin: the `barWidget` entry point of the `manifest.json` in its `sourceDir`, read as the shell reads it (a relative path without `..`, a backslash or control characters, in a manifest with the widget's id). The component belongs to the bar and draws on the same frame. It logs `powerbar: the shell's widget registry has no component for <ids>; loaded from their plugins`. Code: `BarModel.widgetEntryPath`, `WidgetRepair.qml`.
- **INTEG-31** A widget that cannot be loaded (no folder, no readable manifest, no entry point, a QML error) stays a placeholder and is warned about with the reason: `powerbar: <id> has no component and could not be loaded (<reason>)`.
- **INTEG-32** A loaded widget keeps its component while the registry lists it from the same folder, even once the shell registers a fresh one: switching a working widget's component rebuilds it, briefly running two that each register their IPC handler. It is dropped when the widget is unregistered or moves folder. Code: `BarModel.keepRepaired`.
- **INTEG-161** Omarchy's restart cover fades once every screen's bar is mapped and, where the layout has widgets, one has loaded. Code: Bar.qml `drawn()`.
- **INTEG-162** `omarchy-shell shell hideAll` closes every open widget panel. Code: Bar.qml `closePopouts()`.
- **INTEG-163** A theme can arrange the bar itself (the `[bar]` lists in its `theme.toml`). Omarchy then takes the user's `bar.id` away while the theme is on and shows its own bar. The first time that happens, Powerbar runs `omarchy bar use` with its id as it goes, and comes back a moment later. Omarchy saves that as the user's change to that theme, in `theme-layout-edits.json`, so each theme is asked once. Nothing is asked when `shell.json` names another bar or the user already chose a bar for that theme, so `omarchy bar reset` there keeps Omarchy's bar under it. Powerbar must be the running bar when the theme comes on: going straight from a theme set to Omarchy's bar to one not met before stays on Omarchy's bar. Code: Bar.qml `Component.onDestruction`, ThemeKeep.sh.
- **INTEG-164** Under such a theme the bar shows the theme's widgets where it put them, with its settings for them. What the user hid, folded or grouped on their own bar doesn't apply there. A change made there is saved for that theme alone, and the user's layout and groups in `shell.json` stay as they are. Settings that aren't the layout's (style, autohide, appearance) are shared as always. Code: ThemeLayoutModel.js, ConfigStore.qml `readLayout`, `mutate`.
- **INTEG-166** Whose layout a config holds is read from its widgets, at each config from Omarchy and again at each write, not from the theme's name alone. Omarchy reads a new theme's files one after another, and while `omarchy update` runs migrations it shows the user's own layout under any theme. Edits still waiting are saved as the theme's name changes. One that would reach another layout than it was made on is dropped with a warning in the log. Code: ThemeLayoutModel.js `ownerOf`, ConfigStore.qml `editsOn`, Bar.qml themeNameFile.
- **INTEG-165** A widget gets Omarchy's `fixedEdge`: `end` in the Right zone, `center` elsewhere. The active window widget with a fixed width draws its divider by it. Omarchy's `start` is not passed on, as it would turn the indicators' reveal round. Code: ModuleSlot.qml `fixedEdge`.
- **INTEG-143** `status` reports the repair as `runtime.registry`: `{widgets: <count>, stale: [ids], repaired: [ids], failed: {id: reason}}`.

## Omarchy bar compatibility

Omarchy's commands edit `shell.json` (or ask the host shell) and Powerbar
follows the re-injected `barConfig`; none reaches Powerbar's IPC.

- **INTEG-42** The flag file `~/.local/state/omarchy/toggles/bar-off` means the bar is off; a watch on the `toggles` directory re-reads it.
- **INTEG-43** With the flag set, the bar's strip slides past its screen edge as an autohidden bar's does (130 ms out of sight; 180 ms back when the flag goes), with no reserved space (on the notch, the camera's height only, ZONE-82) and no edge strip: the pointer does not bring it back. Its window stays mapped, so widget activity still peeks on badges (on-demand-drawers.md DEMAND-14). While the keyboard mode is active the bar shows anyway and the flag is untouched. Code: `barHidden`; BarPanel `stripAway`, `autoHideShown`.
- **INTEG-44** `omarchy toggle bar [toggle|on|off]` flips the flag, then calls `omarchy-shell -q omarchy.bar syncHidden`.
- **INTEG-45** `omarchy.bar syncHidden` (IPC target `omarchy.bar`, no output) re-reads the flag at once, even if the directory watch went quiet, so a quick on/off pair cannot strand the bar off screen.
- **INTEG-116** While `bar.powerbarAutoHide` is on, `omarchy toggle bar` does not hide the bar: the flag reads as off again and the bar slides out as at its edge, held while the toggle's key (or any modifier if the bind is not found) is down, up to 60 s, and slides away the usual delay after release (a tap: at once). Code: `revealFromToggle`.
- **INTEG-80** `omarchy bar position <top|bottom|left|right>` writes `bar.position`; the bar moves.
- **INTEG-84** `omarchy bar background <opaque|glassy|none|cycle>` writes `bar.background` and drops `bar.transparent`; `omarchy bar transparent <true|false|toggle>` writes `none` or `opaque` there, and `bar.transparent` on an Omarchy from before glassy (toggle: `!= true`); the bar clears, turns glassy or fills (INTEG-10). Omarchy's menu Transparency calls the bar's `cycleBackground()` (`toggleTransparency()` on older shells), which Powerbar answers (appearance.md LOOK-133). Choosing an opacity in Preferences ends the transparency and the slider shows Clear while it is on.
- **INTEG-85** `omarchy bar use <id>` sets `bar.id`; `use omarchy.bar`, `use default`, `use built-in` and `omarchy bar reset` remove `bar.id` (Powerbar is replaced by that bar). An unknown id: `omarchy bar: <id> is not a known bar option; run 'omarchy plugin list'` (Omarchy's text).
- **INTEG-87** `omarchy bar defaults` replaces the whole `bar` object with Omarchy's default (position, transparent, layout, centerAnchor; no `bar.id`), so Powerbar's `powerbar*` keys and groups go and the stock bar becomes active; installed dropbox and tailscale widgets are re-added after `omarchy.workspaces`/`omarchy.tray`.
- **INTEG-88** `omarchy bar put <id> [section] [--before|--after <id>]` has the shell place the widget (`putBarWidget`); a widget already on the bar stays. Powerbar shows it on the next injection with a `powerbarInstance` (INTEG-114) and no saved visibility, so On the bar (INTEG-112).
- **INTEG-89** `omarchy bar move <id> ...` has the shell move the widget (`moveBarWidget`); Powerbar follows the new layout.
- **INTEG-90** `omarchy bar set <id> <key> <value>` has the shell set the entry's option (`setBarWidget`); Powerbar's own `powerbar*` entry keys are untouched. Powerbar's equivalent is INTEG-131.
- **INTEG-81** Powerbar has no `put`, `move` or `set` function of its own; its own placement commands are `setWidget` (INTEG-131).

## Custom widget modules

- **INTEG-91** Entries in `bar.layout.<zone>` with a non-plugin `id` are custom modules; each needs `type`: `command` or `qml`.
- **INTEG-92** `command` modules take `exec` (`~` expands), `interval` seconds, `tooltip`, `onClick`; output is plain text or Waybar-style JSON `{"text","tooltip","class"}`.
- **INTEG-93** `qml` modules take optional `source` (default `~/.config/omarchy/bar/modules/<id>.qml`), are loaded as an `Item`, and receive `bar`, `moduleName`, `settings`.
- **INTEG-94** A QML module defines `implicitWidth` and `implicitHeight`; the bar sets its height to the bar size.
- **INTEG-95** The injected `bar` exposes `foreground`, `background`, `urgent`, `fontFamily`, `position`, `vertical`, `barSize`, `run(cmd)` (runs `cmd` through `bash -lc`, detached), `showTooltip(target, text)`, `hideTooltip(target)`, `requestPopout(owner)`, `releasePopout(owner)`. It has no `shellQuote`: Omarchy's bar README lists `bar.shellQuote(value)`, but neither bar defines it; a widget quotes with `Util.shellQuote(value)` from `qs.Commons`, as Omarchy's own widgets do.
- **INTEG-96** A widget whose component is not available draws as a placeholder until the widget repair (INTEG-27..32) loads it.

## Command line: `omarchy-shell powerbar <function> [args]`

`omarchy shell powerbar ...` is the same. Omarchy offers no way for a plugin
to add an `omarchy` subcommand, so this is the surface. Function names are
case-sensitive. Arguments are plain strings; a JSON value is the one argument
after the setting or widget (quote it for the shell). `help` lists every
function; a test keeps `help` and the IpcHandler in step (the same 31 names).
Code: Bar.qml IpcHandler; BarCli.qml; CliModel.js. Tests: tests/cli.test.cjs, tests/qml/tst_BarCli.qml.

### Answers

- **INTEG-117** Functions that write answer `ok`, or `error: <reason>` (a failure is text, not an exit code, since IPC returns the string). `get`, `status` and listings answer JSON on one line.
- **INTEG-118** A write is validated whole first and then queued exactly as Preferences queues it (300 ms debounce, INTEG-101), so what the CLI changes shows on the bar and in an open Preferences at once, and `ok` means queued, not yet on disk.
- **INTEG-119** If the shell gives Powerbar no way to save, every write answers `error: the shell gives Powerbar no way to save its settings` (checked after the setting name is found, before the value). If the write is refused when queued: `error: Could not save. Check that shell.json is writable.`

### Setting values

- **INTEG-120** A value is parsed as JSON when it parses (`true`, `12`, `"inline"`, `{...}`), else taken as text (`inline`, `SUPER + B`); an empty argument is the empty text. A switch also takes `on` or `off`.
- **INTEG-121** A setting is named by its CLI name or by its `shell.json` key (`autoHide` or `powerbarAutoHide`); `shortcut.<target>` names a shortcut. Unknown: `error: no setting <name>; omarchy-shell powerbar settings lists them`.

Settings (`settings` lists them as JSON `{name, type, key, values|min,max,step}`;
`key` is `bar.<key>`, or `bar.powerbarAppearance` for the appearance ones, or
`bar.powerbarShortcuts` for `shortcut.<target>`). `get` answers the value the
bar uses now, the stored value or its default:

| Name | Type, values | shell.json key | Default |
|---|---|---|---|
| `position` | choice top, bottom, left, right | `position` | top |
| `background` | choice opaque, glassy, none | `background` | opaque (from `transparent`) |
| `transparent` | bool, the older form of `background` | `transparent` (`background` on an Omarchy with glassy) | false |
| `style` | choice flat, floating, islands, notch (layout-zones.md ZONE-82) | `powerbarStyle` | flat |
| `largeBar` | bool | `powerbarLargeBar` | false |
| `spacingMode` | choice slots, gaps | `powerbarSpacingMode` | slots |
| `spacing` | number 0 to 16, step 1 | `powerbarSpacing` | 4 |
| `autoHide` | bool | `powerbarAutoHide` | false |
| `autoHideActivity` | bool | `powerbarAutoHideActivity` | true |
| `readableOverlay` | bool | `powerbarReadableOverlay` | true |
| `animations` | bool | `powerbarAnimations` | true |
| `onDemand` | choice drawer, inline, menu | `powerbarOnDemand` | drawer |
| `dotsBadge` | bool | `powerbarDotsBadge` | true |
| `keyLegend` | bool | `powerbarKeyLegend` | true |
| `preferencesTilt` | bool | `powerbarPreferencesTilt` | true |
| `frameLog` | bool | `powerbarFrameLog` | false |
| `tuning` | bool | `powerbarTuning` | false |
| `notchWidth` | number 40 to 600, step 1 (logical px; the camera's keep-out, ZONE-89) | `powerbarNotchWidth` | the camera housing (191 at scale 2 on a 14" Pro), 191 on a machine without a notch; `get` answers the width in use, `null` with no notch and none set |
| `notchHeight` | number 16 to 96, step 1 (logical px; on a notched screen) | `powerbarNotchHeight` | the detected height (Omarchy's `[bar] notch-height`, else the described rows: 32 at scale 2); `get` answers the height in use, `null` with no notch and none set |
| `revealSeconds` | number 1 to 60 | `powerbarManagedRevealSeconds` | 2.5 |
| `entryGraceSeconds` | number 1 to 15 | `powerbarManagedEntryGraceSeconds` | 1 |
| `exitGraceSeconds` | number 1 to 15 | `powerbarManagedExitGraceSeconds` | 1 |
| `shape.scope`, `surface.scope`, `shadow.scope` | choice theme, all, this | `powerbarAppearance` | `all` when shared values exist for the tile, else `theme` |
| `shape.rounding` | number 0 to the bar's pill limit (`ceil(barSize / 2 / spacing scale)`, so it depends on thickness), step 1 | `powerbarAppearance` | theme's corner radius |
| `shape.borders` | bool | `powerbarAppearance` | true |
| `shape.borderWidth` | number 0.5 to 3, step 0.5 | `powerbarAppearance` | theme's border width |
| `surface.opacity` | number 0 to 100, step 5 | `powerbarAppearance` | theme's bar background alpha (100 if none) |
| `surface.blur` | bool | `powerbarAppearance` | false |
| `surface.overWindows` | number 0 to 100, step 5 | `powerbarAppearance` | 65 |
| `surface.text` | choice theme, light, dark | `powerbarAppearance` | theme |
| `shadow.enabled` | bool | `powerbarAppearance` | false |
| `shadow.softness` | number 2 to 24, step 1 | `powerbarAppearance` | 16 |
| `shadow.strength` | number 5 to 60, step 5 | `powerbarAppearance` | 30 |
| `shortcut.bar:keys`, `shortcut.bar:search`, `shortcut.group:<id>`, `shortcut.widget:<plugin id>` | keys text | `powerbarShortcuts` | see INTEG-125 |

Setting names are those of Preferences. `set` of `style` also drops `powerbarIslands`. The settings earlier versions had answer what took their place: `zones` (and `powerbarZones`) `error: zones are always five; see set style notch`, `centerAnchor` `error: the center box is the Center zone; move a widget there with setWidget <widget> {"zone":"center"}`.

### Functions

- **INTEG-122** `status` answers JSON `{bar, version, theme, settings: {<name>: value}, widgets, groups, shortcuts, runtime}`; `runtime` is `{barOff, hidden, held, screens: [{screen, shown, peeking}], keys, drawer: {zone, group} | null, preferences: {open, page}, registry, build}` (`page` is `Layout`, `Groups` or `Bar` while open, else `""`; `registry`: INTEG-143; `build`: the digest of INTEG-147).
- **INTEG-123** `get <setting>` answers the value as JSON (`"top"`, `true`, `4`; a shortcut: INTEG-125).
- **INTEG-126** `set <setting> <value>` writes the setting: bar options through `bar.<key>`; `style` through the style writer; appearance tiles through Preferences' scope and look writers. Answers `ok` or one of these errors:
  - `error: <name> is true or false` (switch), `error: <name> is one of <a, b, c>` (choice), `error: <name> is a text value`, `error: <name> is a number`, `error: <name> is from <min> to <max>`, `error: <name> moves in steps of <step>` (a numeric string such as `"4"` quoted is not a number).
  - appearance look settings while the tile follows the theme: `error: <tile> follows the theme; set <tile>.scope to all or this first`.
  - `scope` and `surface.text` before the theme is known: `error: the current theme is not known yet`.
- **INTEG-127** `reset <setting>` returns it to its default: a bar option's key is deleted from `shell.json`; `style` deletes `powerbarStyle` and `powerbarIslands`; a scope returns to its default scope; a look value is deleted from the scope the tile follows (when the tile follows the theme: `ok`, nothing changes); `surface.text` returns to `theme`; a shortcut returns to its default (INTEG-125). Same unknown-setting and cannot-save errors.
- **INTEG-128** `toggle <setting>` flips a bool setting (`true` becomes `false`, anything else becomes `true`); other types: `error: <name> is not a switch`.
- **INTEG-129** `settings` answers the table above as a JSON array plus the entry `{name: "shortcut.<target>", type: "shortcut", key: "bar.powerbarShortcuts", targets: ["bar:keys", "bar:search", "group:<id>", "widget:<plugin id>"]}`.
- **INTEG-130** `widgets` answers a JSON array, one per layout entry in layout order: `{id, instance, name, zone, index, visibility, group, activityPeek, badgeProperty, urgentProperty, settings}`; `visibility` is `shown`, `managed` or `hidden` (as drawn now); `zone` is the list it is in (`left`, `centerBegin`, `center`, `centerEnd`, `right`); `group` is the group id or `""`; `settings` holds the entry's own options (everything except `id` and `powerbar*` keys).
- **INTEG-131** `setWidget <widget> <json>` takes a widget by instance key, or by plugin id when only one is on the bar, and a JSON object with any of `zone` (`left`|`centerBegin`|`center`|`centerEnd`|`right`), `visibility` (`shown`|`managed`|`hidden`), `before` (a widget selector, or `""` for the zone's end), `group` (a group id, or its name when no other group has it, or `""` for none), `activityPeek` (bool), `badgeProperty`, `urgentProperty` (property names, `""` for the default). The change lands whole or not at all. A widget that only changes visibility keeps its place; naming `before` or another `zone` moves it (a neighbour brings it to that zone; no neighbour: the zone's end). Errors:
  - `error: name a widget by its id or instance`, `error: no widget <sel> in the layout`, `error: <sel> is on the bar <n> times; name one instance: <key>, <key>`
  - `error: a widget change is a JSON object such as {"visibility":"managed"}`, `error: unknown field <f>; fields are zone, visibility, before, group, activityPeek, badgeProperty, urgentProperty`
  - `error: zone is one of left, centerBegin, center, centerEnd, right`, `error: visibility is one of shown, managed, hidden`, `error: before names a widget, or "" for the zone's end`, `error: group is a group's id, or "" for none`, `error: activityPeek is true or false`, `error: badgeProperty is a property name, or "" for the default` (same for `urgentProperty`), `error: <value> is not a property name`
  - `error: a widget can't go before itself`, `error: before names a widget in the <zone> zone, not <zone>`
- **INTEG-132** `groups` answers a JSON array: `{id, label, icon, iconFont, iconImage, iconTint, zone, before, visibility, face, tooltip (bool, or null if unset), badge, badgeMode, memberDisplay, members: [{instance, id}]}`.
- **INTEG-133** `newGroup <name>` makes a group named by the trimmed name (at most 80 characters; empty gives `New group`) and answers `{"id":"g-<time>-<random>"}`.
- **INTEG-134** `setGroup <group> <json>` takes a group by id, or by name when unique, and an object with any of `label`, `icon`, `iconFont`, `iconImage`, `iconTint`, `zone`, `before`, `visibility`, `face`, `tooltip`, `badge`, `badgeMode`, `memberDisplay`, `members` (widget selectors; leavers go first, the rest are appended in the order given). Choices: `visibility` shown|managed|hidden; `face` glyph|text|both; `badgeMode` sum|members; `memberDisplay` native|name|both; `iconTint` text|own; `iconFont` omarchy or `""`. Errors: Values it would not keep whole are refused: a label over 80 characters (`error: label is at most 80 characters`), an icon of more than one glyph or emoji (`error: icon is one glyph or emoji`), an `iconImage` that is not an absolute path to a `.svg` or `.png` without `..` (a URL included: `error: iconImage is an absolute path to an SVG or PNG`).
  - `error: no group <sel>`, `error: <n> groups are called <sel>; name one by id: <id>, <id>`
  - `error: a group change is a JSON object such as {"label":"Media"}`, `error: unknown field <f>; fields are <list>`
  - `error: <field> is one of <choices>`, `error: tooltip is true or false` (same for `badge`), `error: label is a name`, `error: <icon|iconImage> is a glyph or an image path`, `error: zone is one of left, centerBegin, center, centerEnd, right`, `error: before names a widget, or "" for the zone's end`, `error: members is a list of widgets, by id or instance`, `error: iconFont goes with icon`
  - `error: before names a widget in the <zone> zone` (neighbour outside the group's zone); a member selector fails as in `setWidget`.
- **INTEG-135** `removeGroup <group>` dissolves the group (its widgets stay); selector errors as `setGroup`.
- **INTEG-125** `shortcuts` answers `{ready, shortcuts: [{target, name, keys, source, fallback, positional, ready, live}]}` (`live` only for a shortcut set in Powerbar: whether Hyprland has it bound, KEYS-72) for `bar:keys` and `bar:search` (always listed), every group, every widget id and any other target in `powerbarShortcuts`, keeping only those that hold keys, have a positional bind or have a source; it then re-reads Hyprland, so the next answer is current. `get shortcut.<target>` answers that one object. `set shortcut.<target> <keys>` takes keys like `SUPER + B`, `""` for none (Omarchy's own bind goes too), or `{"keys":"...","replace":true}` to take keys another bind holds; `reset shortcut.<target>` restores the default. Errors:
  - `error: a shortcut is keys such as "SUPER + B", "" for none, or {"keys": "…", "replace": true}`
  - `error: no group <id>`, `error: a shortcut target is bar:keys, bar:search, group:<id> or widget:<plugin id>`
  - `error: a shortcut change is still being applied; try again in a moment`, `error: reading Hyprland's shortcuts; try again in a moment` (first use; retry)
  - keys Hyprland cannot bind: the text from `ShortcutModel.bindable`.
  - taken: `error: <keys> is taken by <description>[, ...]; to take it anyway: omarchy-shell powerbar set shortcut.<target> '{"keys":"<keys>","replace":true}'`.
- **INTEG-140** `clearShortcuts` removes every shortcut Powerbar set and its block in `bindings.lua` (Omarchy's own binds come back); `ok`, or the errors of INTEG-125 while shortcuts are being written or read. The README's removal steps run it before `omarchy plugin remove`. Code: BarCli.qml clearShortcuts()
- **INTEG-136** `show`: if the bar is switched off (`bar-off`), runs `omarchy-toggle-bar off` (it comes back); if `autoHide` is on, holds the bar out until `hide` (as the pointer at its edge). `hide`: if `autoHide` is on, lets the bar slide away; otherwise, if the bar is not off, runs `omarchy-toggle-bar on`. Both answer `ok` at once. Turning `autoHide` off releases the hold.
- **INTEG-137** `keysOn` starts the keyboard mode on the focused monitor's bar (`ok` if already on); `error: not while Preferences are open` or `error: no bar to put the cursor on` when it cannot. `keysOff` ends it (`ok` always). `keys` toggles it (no answer). `keysSearch` starts it with the search open, or ends it while a search is open (keyboard.md KEYS-83). `keysStatus` answers its state as JSON (keyboard.md).
- **INTEG-147** `build` answers `{version, digest, commit, dirty, loadedAt, restartNeeded, dir}`: the code this shell runs. Each time the bar loads it runs `BuildStamp.sh` on its own folder (`dir`), and the shell process's first answer stands (`BuildModel.js`) until the shell restarts, `loadedAt` included: a plugin rescan rebuilds the bar on the code Qt already holds, so a later answer describes the disk, not the running code. `version` is the manifest's, from the same stamp. `restartNeeded` is whether the latest answer differs (INTEG-160). `digest` is 12 hex digits of a SHA-256 over the names and contents of the top-level `*.qml`, `*.js`, `*.sh`, `manifest.json` and `notch-panels.json` and the compiled shaders `shaders/*.qsb`, so a copy without `.git` (a box, `omarchy plugin add`) has its checkout's digest; `commit` is the short git commit when the folder is a git work tree, else `""`; `dirty` is whether any of those files differ from it. `digest` is `""` until the stamp has run (the first moments after load). `tools/build-check.sh [-b BOX]` runs the same stamp on the checkout and compares: `current: …` (exit 0), `stale: …` with both sides (exit 1: restart the shell), `no answer: …` (exit 2). `tools/smoke.sh` asserts the box is current. Code: BuildStamp.sh, BuildModel.js, Bar.qml `buildStamp`, BarCli.build()
- **INTEG-160** When the bar loads again in the same shell process and `BuildStamp.sh` answers a different digest from the running code (`omarchy plugin update` ends in `omarchy-shell shell rescanPlugins`, which unloads the bar and loads it back), Powerbar sends one critical, transient notification, "Powerbar updated", that names `omarchy restart shell`: it stays until dismissed and does not come back after that restart. Each new set of files asks once; a rescan on the same files stays quiet. A file edit or a `git pull` with no rescan brings no notification: `tools/build-check.sh` catches that. Code: BuildModel.observe, Bar.qml `restartNotice`
- **INTEG-138** `help` answers a JSON array of `{call: "omarchy-shell powerbar <fn> <args>", does: "<text>"}`, one per function above.

### Panels and drawers

- **INTEG-46** `preferences` opens Preferences on the focused monitor, or on the first screen when none is focused. `closePreferences` closes it.
- **INTEG-48** `preferencesPage <n>` opens Preferences (if closed) at page `n`: 1 Layout, 2 Groups, 3 Look, 4 Behavior, 5 Tuning while `powerbarTuning` is on (INTEG-155); `n` above the last page opens the last; 0 or negative opens Layout. Code: PreferencesModel.pageIndex().
- **INTEG-150** `preferencesKeyboard` opens Preferences (if closed) on the focused monitor at the Behavior page, the cursor on the "Bar keyboard" shortcut row; when Preferences are open it switches to that page. The first start's notification runs it (KEYS-84).
- **INTEG-155** `bar.powerbarTuning` (bool, default `false`; only `true` turns it on; not in Preferences) adds the Tuning page to Preferences (PREFS-132), the development numbers behind the look, and has Tuning keep them in `~/.cache/powerbar/tuning.json`; applied live: turning it on loads the file (or the defaults when there is none) and adds the page and its tab, turning it off puts the defaults back and removes them (Preferences on that page go to Behavior). While off the file is neither read nor written, so what everyone sees is the defaults. For development, like `powerbarFrameLog` (INTEG-146), which the page also switches. Code: BarModel.options, Bar.qml, Tuning.qml, Preferences.qml, TuningEditor.qml.
- **INTEG-54** `groupsPreferences` opens Preferences at Groups (page 2).
- **INTEG-49** `managed <zone>` (`left`, `centerBegin`, `center`, `centerEnd` or `right`; the three center lists open the center's drawer) opens that zone's On demand drawer for the keyboard on the focused monitor's bar (another monitor's only while no monitor is focused, as `keys` picks it); any other zone, or a focused monitor with no bar, does nothing and answers nothing. `closeManaged` closes the open drawer or group menu.
- **INTEG-52** `group <id>` opens that group's drawer on the focused monitor's bar for the keyboard (chosen as `managed` does); nothing happens if the id or monitor is unknown. `toggleGroup <id>` closes it when that group's drawer is open, else opens it.
- **INTEG-56** `drawerStatus` answers `{"opened": false}` with no drawer, else JSON with `opened`, `aside`, `opacity`, `zone`, `groupId`, `memberDisplay`, `stripVertical`, `surfaceRole`, `surfaceRadius`, `themeRadius`, `crossLength`, `desiredCross`, `reveal`, `width`, `height`, `entered`, `sourceHovered`, `hovered`, `keyboard`, `cursor`, `selectionVisible`, `focused`, `ids`, `count`.
- **INTEG-57** `managedStatus` answers an array of On demand widgets: `{id, key, zone, revealed, mainVisible, inDrawer, panelOpen, observing}`.
- **INTEG-58** `popupStatus` answers an array of open widget panels: `{position, x, y, width, height, screenWidth, screenHeight, gap, barExtent}`; `[]` when none.
- **INTEG-157** A widget's panel (Omarchy's KeyboardPanel) opens Omarchy's gap off the bar's visible edge (the bar window's `metrics.extent`, the floating bar's edge gaps included), never over the bar, on the bar and from a drawer or menu row (on-demand-drawers.md DEMAND-51). Powerbar binds the panel's `gap` to what its own measure leaves: Omarchy since r7412 places the card `barThickness + gap` from the screen edge (`barThickness` is `bar.barSizeFor(screen name)`, the bar's size without edge gaps); an older Omarchy places it `barH + gap`, from the bar window's whole height, drawer and shadow space included. Before, Powerbar only knew the older measure, and on the newer Omarchy every panel opened over the bar. Code: Bar.qml placeWidgetPopups.
- **INTEG-159** A widget's panel taking over from another widget's open panel in the same zone (a click on the other widget, or a panel's own Left/Right switching) starts its card where the last card stood, at its size, and morphs it into its own place while its content fades in, as under Omarchy's bar; a panel taking over in another zone, or on another screen, opens fresh. The Centre's three lists count as one zone. Omarchy's panel (KeyboardPanel) reports its card through `bar.notePopoutCard` while open and asks `bar.popoutCardFor(owner)` as it opens; Powerbar's own bar (handed to Omarchy's widgets) and the plugin facade (handed to third-party widgets) both answer, keeping only a screen name and four numbers and taking the zone from the bar's own slots. Before, neither answered and every switch opened a fresh card. Code: Bar.qml popoutCardFor, notePopoutCard, pluginBarApiFor.

## Multi-monitor

- **INTEG-66** The focused monitor is Hyprland's; with none, `focusedScreenName()` is `""`.
- **INTEG-67** `preferences` (and so `preferencesPage`, `groupsPreferences`) fall back to the first screen when no monitor matches; `managed`, `group` and `toggleGroup` do not (INTEG-49, 52).
- **INTEG-68** A widget's image for the drawer and name card is captured on its own screen's bar only.

## Config write flow

- **INTEG-101** Edits from Preferences, drags and the CLI are queued; 300 ms after the last (waiting for in-flight settles) they are applied in one `shell.mutateShellConfig`, and the host reloads the file and injects `barConfig` again.
- **INTEG-149** The write, the heal's too (INTEG-158), also waits while the user is at the bar: the pointer on any bar or in a drawer, the keyboard mode on, or a widget's panel open (Bar.qml barInUse). Omarchy's handling of a write re-registers every bar widget and stalls the shell for hundreds of milliseconds, so it lands where the stall goes unseen: 300 ms after the last of those ends. Still at the bar 20 s after the last edit, it is written anyway. Preferences is not the bar: its edits keep the 300 ms debounce (the keyboard mode ends when it opens, KEYS-81). Before, a drag's write landed 300 ms after the drop, under a pointer still on the bar, and keyboard drags held it only while Shift was down. Code: ConfigStore.qml idle, idleWait.
- **INTEG-102** Until then the bar shows the queued edits on top of the host's config; a `barConfig` arriving meanwhile does not undo them.
- **INTEG-103** If the write fails the bar shows the host's config again and Preferences' footer reads `Could not save. Check that shell.json is writable.`
- **INTEG-144** Powerbar writes shell.json only while the bar config the shell last delivered (under any queued edits) names Powerbar as the bar (`bar.id`). Omarchy saves its whole config with every bar write, and a shell.json it could not read (caught mid-write by another program) leaves it holding its defaults, which name no bar; a write then would save those defaults over the user's file. So with a config that does not name Powerbar: no edit is queued or written, the first-start ids are not written, and queued edits are dropped with `powerbar: the shell's config no longer names Powerbar as the bar; <n> change(s) not saved`. Code: `BarModel.ownsBarConfig`, ConfigStore.qml `canWrite()`, `flush()`.
- **INTEG-145** An edit that throws on the config (a malformed entry it did not expect) is dropped with `powerbar: a config change failed and was dropped: <error>`; the other queued edits are shown and written, and `writeConfig` answers false for it, so Preferences' footer reads `Could not save…`. Code: ConfigStore.qml `runEdits()`.
- **INTEG-148** A layout entry another writer saved without Powerbar's keys gets them back. Omarchy's `updateEntryInline` (a widget changing its own settings: the clock's format cycle, the tray pinning an icon) saves the entry as `{id}` plus the settings it was handed, which drops `powerbarInstance` (the clock, power, tailscale) and, from the tray, every `powerbar*` key; a new instance id would take the widget out of its group (its members are instance ids) and the next prune would remove it from `powerbarGroups` for good. So the bar keeps the layout it last showed, and a delivered config with an entry lacking `powerbarInstance` is not shown: each such entry takes the `powerbar*` keys it lacks (a key the writer set stays) from a previous entry of the same id whose instance is not in use, the same zone and position first, then the same zone, then any zone; the keys go back with the heal (INTEG-158), so the bar shows the entry with them at once and shell.json has them after the next write. A widget removed and added back elsewhere in one write keeps its old instance the same way. No match (a new widget, the bar's first config): new ids as before. When the heal cannot be queued, the config is shown as delivered and new ids follow once it can be; after a failed write the host's config shows again and the next config from the host is healed from it. New ids and the group prune are decided in the same heal, after the keys are back. Code: `BarModel.lostKeys`, `BarModel.applyLostKeys`, `HealModel.heal`.
- **INTEG-139** On shutdown queued edits are flushed.
- **INTEG-151** Powerbar makes its own folders private as it creates them. As the bar loads it creates `$XDG_CACHE_HOME/powerbar/widgets` under `umask 077`, so that folder and `powerbar` above it are 0700 before any widget image, `faces.json` or `glyphs.json` is written in them; the files keep the shell's umask, but no other user can open the folder they are in. The icon picker copies and pastes under `umask 077`, so `$XDG_DATA_HOME/powerbar/icons` (and `powerbar`) are 0700 and each icon 0600. As the bar loads it also closes `$XDG_CACHE_HOME/powerbar` and `$XDG_DATA_HOME/powerbar` with everything in them (`chmod -R go=`), so folders and files an earlier version made 0755 and 0644 become 0700 and 0600 on the next start; a folder that is a link or owned by another user is left alone. A widget image can show private text (a window title, a track), which is why. Code: Bar.qml (the Process after captureWidgetImages); IconPicker.qml copier, clipImage.
- **INTEG-152** Omarchy's bar layout has six sections: `left`, `centerBegin`, `center`, `centerEnd`, `right` and `tray` (widgets drawn in the tray's drawer). Omarchy puts a newly installed widget in `centerEnd`. Powerbar's five zones are those sections, so both bars read one config the same way (layout-zones.md ZONE-1):
  - **Read** (SectionsModel.read, before a config is drawn or edited): older shapes become the five lists (ZONE-91). Entries in `tray` are drawn as on-demand widgets right after `omarchy.tray` (at the end of the right zone without one), keeping a visibility they already have; `tray` itself is left as it is.
  - **Write** (SectionsModel.write, around every ConfigStore write): the five lists as they are. An Omarchy without the center's sections gets three lists back, with `bar.centerAnchor` and `bar.powerbarFiveZones` (ZONE-93).

  Code: SectionsModel.js; Bar.qml onBarConfigChanged, normalizeLayout; ConfigStore.qml mutate.
- **INTEG-153** An icon moved out of Omarchy's tray is a layout entry of its own, `{ "id": "powerbar.tray.<app>", "type": "trayItem", "item": "<tray id>", "title": "<tray name>" }` plus the usual `powerbar*` keys, so it can be On the bar, On demand, Hidden or in a group like any widget. In the same write its tray id joins the `hidden` list of every `omarchy.tray` entry (a bare `"omarchy.tray"` string becomes `{ "id": "omarchy.tray" }`) and leaves their `pinned` list, which the tray keeps exclusive with `hidden`; the tray then stops drawing it. Putting it back removes the entry and takes the id off `hidden`, unless the tray had hidden it before it moved (`trayHidden: true` on the entry) or another entry still stands for it. The entry finds its icon by tray id, then by tray name (case-insensitive), for apps that take a new id each launch. While the app is not running, or its icon is passive, the entry takes no room and no placeholder (ManagedModel.placeholder), and drawers, menus and the dots leave it out (the slot's `blank`), as the tray does; it comes back when the app does. On Omarchy's own bar an entry of an unknown type draws nothing, and the tray's Manage popup lists the icon as hidden, where it can be shown again. Code: TrayItemsModel.js moveOut, moveBack, find; ManagedModel.placeholder.
- **INTEG-154** A moved tray icon works as it does in Omarchy's tray (plugins/bar/widgets/Tray.qml): left click activates the app, or opens its menu when the app has only a menu; middle click is its secondary action; right click opens its menu (again: closes it); the wheel scrolls it; hovering shows its tray name. Clicks come through the bar's own press routing (`triggerPress`), so they work in drawers and groups; Enter in the keyboard mode opens the menu, or activates an app without one. The menu is a port of the tray's: a popup card on the popup colours, submenus opened in place with a back row, a click on a row triggers it and closes the menu. An app without a menu model draws its own at the icon's centre. Code: TrayItemWidget.qml, TrayMenu.qml; Bar.qml trayItemComponent.
- **INTEG-141** Failures that change what the user sees are logged to the shell log with a `powerbar:` prefix: a config write the shell refused (the bar shows the saved config again), a drop that failed (the widget stays where it was), an unreadable widget face cache, shortcuts not written (with the exit status), and the registry heal (INTEG-31). Code: ConfigStore.qml flush(), ShortcutStore.qml applyProc
- **INTEG-156** A widget's drawn icon that fills its parent (`anchors.fill: parent` in an `iconComponent`, as Omapop's mark does) gets the icon canvas the kit meant for it. Omarchy's BarIconButton loads the component in a Loader with no size of its own and gives the loaded item the canvas only when the item has no width, so such an icon stays 0 x 0 and paints nothing, on Omarchy's own bar too. When a widget loads, Powerbar sizes each such Loader to the button's canvas (`sourceSize`), so the icon draws on the bar, in strips and menus, and in Preferences' captures. Code: HighlightModel.unsizedIconLoaders; Bar.qml sizeDrawnIcons (from the slot's injectProps).
- **INTEG-142** A widget hosted by Powerbar gets Omarchy's service-less entry facade, as under any third-party bar: `bar.shell.serviceFor(<its own id>)` returns null, so a `bar-widget` + `service` plugin's button and panel do nothing while its service runs. Omarchy's design since #9618, not Powerbar's; README Known limitations links the open issues (#11051, #11713, #11796, #12648, #13289, #13794; #14101 closed as a duplicate of #11051) and PRs (#13633, #13194, #13471, #11970, #12260; #13842 logs denied lookups), none merged as of 2026-10-23. Code: Omarchy shell.qml pluginShellForBarEntry; Powerbar does not override it.

---

## Doc drift

- README.md "Command line" (being rewritten): check that its function list equals `help` (31 functions, INTEG-138) and that groupsPreferences opens Groups, not Bar (Bar.qml:595 `setPage(1)`; the earlier draft of this file said Bar).
- Bar.qml:642 comment says "the 30 s guard"; the code guard is 60 000 ms (Bar.qml:653 `< 60000`).

## Open questions

- INTEG-Q1: when does the host bump `barWidgetRegistry.revision`? The shell, not Powerbar, decides; Powerbar only re-checks 2.5 s after any change.
- INTEG-Q2 (answered): the heal's edit is `HealModel.apply` (INTEG-158), which calls `AppearanceModel.migrate` (INTEG-35), `pruneThemes` (INTEG-36) and `GroupsModel.pruneMembers` (INTEG-40).
- INTEG-Q3 (answered): `preferencesPage 0` and negative numbers open Layout, since `PreferencesModel.pageIndex` clamps them to page 1 before `setPage` sees them (tests/preferences.test.cjs).
