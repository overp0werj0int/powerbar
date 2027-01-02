# Changelog

## Unreleased

- Works with Omarchy r10133, which adds `qs.Ui.KeyCap`. Powerbar's own keycap
  component (`KeyCap.qml`) is now `KeyBadge.qml`, so Omarchy's type no longer
  shadows it or stops the bar from loading.
- **Supertheme support.** Powerbar stays on under themes that arrange the bar
  themselves (Omarchy 95, OmacOS 9, OmacOS X, Omadore 64, Omiga Workbench).
  Omarchy used to put its own bar back there.
  - The bar shows the theme's widgets where the theme puts them. Changes you
    make there are kept for that theme, and your own layout and groups stay as
    they are.
  - `omarchy bar reset` while such a theme is on keeps Omarchy's bar for it.
  - A theme's line along the bar and its pinstripes are drawn, as on Omarchy's
    bar.
  - Themes that draw their own cards or arrange the bar show their own look,
    menus included, even if you share a look with every theme. Pick
    *Everywhere* on Look to use yours there too.
  - Preferences take on a theme's whole look: its frame, bevels and pinstripes
    on the page, its buttons for widgets and keycaps, its text fields. Marks
    stay readable where the theme's accent is not, and the layers and the key
    legend fit under a theme with a tall font.
  - Names in menus stay readable under a theme whose cards are another colour
    than its bar (Gameboy).
  - The menu bar, the window list and the screen title are no longer cut at
    160 px, and the active window widget keeps its divider and its width.
  - A theme's picture frame no longer covers islands in another colour than
    their text is for (Gameboy).
  - Groups in the center move to the right, as its widgets do, while a theme
    has the dock in the bar.

## 0.11.0 — 2026-12-28

Powerbar for the latest Omarchy, r9881. The bar shows sooner after a shell
restart, drawers stay readable on a clear bar, and reveals keep clear of their
neighbours.

### Before you update

- **Omarchy r7830 and later need 0.11.** On those builds 0.10.0 can't open the
  hidden indicators, and third-party bar widgets lose their bar API.
- **Restart the shell after the update**, with `omarchy restart shell`. The bar
  runs the old code until then. From this version on, Powerbar sends a
  notification when an update waits for that restart.

### Highlights

- **A quicker start.** The bar shows about a quarter sooner after a shell
  restart (2.3 s to 1.7 s in a test desktop).
- **Readable drawers on a clear bar.** When the bar turns its text dark for a
  light wallpaper, or light for a dark one, drawers, menus and tooltips turn
  their background with it.
- **Reveals keep clear.** A hover reveal no longer runs over the zone beside
  it. Neighbours give way, and what still doesn't fit goes on a shelf.
- **One island round the camera.** On a notched screen the Islands style wraps
  the camera in a single island with the camera in its middle.
- **Tidier Preferences.** Every card has the same padding, the Look, Behavior
  and Tuning pages are as compact as Layout and Groups, and a new Details strip
  on Look holds the switches for how things look.

<details>
<summary>Every change in this release</summary>

- Works with Omarchy r9881. The bar shows about a quarter sooner after a shell
  restart (2.3 s to 1.7 s in a test desktop). Widgets that are not on the bar
  and Preferences pages that are not open are no longer compiled at start, and
  the bar's code is split into files that compile faster. The first time you
  open Preferences takes about 0.15 s longer.
- A clear bar on a wallpaper too busy for any text colour keeps its surface,
  so its text stays readable.
- Icons in drawers and menus are readable when a clear bar turns its text dark
  for a light wallpaper (or light for a dark one). Drawers, menus and tooltips
  now turn their background with it.
- Super+Ctrl+1 to 9 show again as the widgets' shortcuts, and count panels on
  the focused monitor's bar.
- Panels of third-party widgets take the panel text colour, and those widgets
  can tell when the bar is hidden or the screen is locked.
- Omarchy's restart cover waits for the bar to be drawn.
- Works with Omarchy r7830, which moved the indicators' reveal into the
  widget. The hidden indicators open again with the centre hover and keyboard
  mode, with no empty gap left where they would show, and hovering a
  neighbour no longer opens them. Third-party bar widgets get their bar API
  again; it failed with `Cannot assign to non-existent property
  "centerSectionRevealHeld"`.
- Every card in Preferences now has the same padding. Tiles, Look, Behavior
  and Tuning strips and inspector strips keep controls 8 px from their edges
  on all four sides, with text 13 px in. Strips no longer carry extra room at
  the bottom, and a focused fader stays inside its strip's padding.
  Border thickness is now called Border width, and Back to the camera's size
  is now Use the camera's size, so both fit a strip on a 1512 px screen.
- Scroll bars no longer sit in the middle of a tile's padding. They stand at
  the rows' right end, and rows that scroll make room for them.
- The icon picker and the dropdown list follow the same spacing scale.
- Group icons on the Groups page are in the accent colour, as on the Layout
  page.
- Enter on a group on the Layout page now starts at its first card, Edit
  group, and not at its shortcut.
- The Look, Behavior and Tuning pages are as compact as the Layout and Groups
  pages: strips sit as close as zones do and have a tile's padding. Details
  lies on a plate of its own, a layer's gap below the strips, so its text is
  the same size as theirs. Border width now fits its strip.
- On the Layout page with two different screens, the bar layer's widget count
  no longer runs through the Preview picker. It sits under the picker now.
- The count on a zone's dots now sits as far right of the dots as above them,
  midway to the bar's edge, on every bar size and style. It used to follow the
  highlight's corner, so it drifted away on taller bars and a flat large bar
  cut it off at the top of the screen.
- Readable over windows, Animations, Pages in perspective and Count on the
  dots moved from the Behavior page to the Look page, in a new Details strip
  across the bottom of the plate. Their settings keep their names and values.
- After `omarchy plugin update`, the bar keeps running the old code until the
  shell restarts. Powerbar now says so in a notification, and the README's
  Update section says to run `omarchy restart shell`.
- `omarchy-shell powerbar build` reports the code the shell really runs. It
  used to report the new files after an update. Its new `restartNeeded` field
  tells you when an update waits for that restart.
- Highlights in a flat bar's corners follow the screen's rounded corners, as
  they do on the other styles. Islands now nest there too: a scope error kept
  them from it, and warned in the shell log, on a notched screen.
- A hover reveal no longer runs over the zone beside it when that zone can't
  give enough room, as on a side bar with long Workspaces. The widgets next to
  the reveal give way too, and the hovered icon stays under the pointer. They
  leave no dots of their own, so only the zone beside it shows dots. When
  nothing else can give way, that zone hides until the pointer leaves.
- Hovering the indicators no longer sometimes folds widgets and slides the
  centre, in place of the neighbours giving way.
- Moving the bar to another edge while a reveal is open no longer leaves the
  centre where it sat on the old edge. On a notched screen it used to cover the
  camera until the reveal ended.
- A zone too long to expand fully in the bar now shows what fits, and the rest
  goes on a shelf at its dots, once its neighbours have given way.
- In keyboard mode the indicators reveal their icons while the cursor is on
  them, not from the moment it enters the Center zone until the mode ends. The
  arrows now reach every widget in order, including those that gave way.
- On a notched screen the Islands style has one island round the camera, in
  place of one on each side. Its arms are as long as each other while the zones
  beside them leave room, so the camera is its exact middle, and the shorter
  one keeps its widgets beside the camera.
  A standard bar is 36 px thick there, to keep a band under the camera.

</details>

## 0.10.0 — 2026-11-04

Five zones, new ways to keep widgets out of the way, and a Preferences window
rebuilt as an exploded view of your bar. Omarchy r7569 and later need this
version.

### Before you update

- **Omarchy r7569 and later need 0.10.** Those builds remove
  `ScreenMoveRemap`, and 0.9.6's bar fails to load on them. Powerbar now keeps
  its own remap.
- **Zone modes are gone.** Three zones, Two zones, "Pinned to screen center"
  and "Keep at screen center" make way for the five zones. Your layout is read
  into them once, and the arrangements each mode kept are copied to
  `~/.cache/powerbar/zone-layouts-<date>.json` first. `set zones` and
  `set centerAnchor` say what replaced them.

### Out of the way

- **On a shelf.** A fourth On demand display: the drawer grows out of the bar
  as one surface with it, in the bar's colours, with curved corners and one
  border round both (`omarchy-shell powerbar set onDemand shelf`).
- **In a menu.** Each zone's dots open a menu of its On demand widgets with
  their icons and names, walked with the pointer or the keys. An On demand
  group is a row that opens a submenu.
- **Tray icons on the bar.** Preferences > Layout has an In the tray plate.
  Drag an icon onto the bar, On demand, Hidden or into a group and it works as
  a widget, with the tray's click, right-click menu and scroll. Drag it back
  and the tray shows it again.
- **Readable over windows.** Drawers, menus, the key legend, search and
  tooltips keep a minimum opacity on a clear bar (Look > Surface > Over
  windows, 65 % by default).
- **Activity peeks while the bar is off.** With the bar switched off, a widget
  that changes still comes out alone on its badge.

### The bar

- **Five zones.** The bar's zones are now Omarchy's sections: Left, Left of
  center, Center, Right of center and Right. Widgets Omarchy puts in its new
  sections show on Powerbar, and the stock bar reads Powerbar's layout the
  same way.
- **Notch is a style.** Black ears on the notched screen's top edge, islands
  elsewhere, and the bar can move to another edge. Drawers and menus hang from
  the ears as one surface, and a zone's menu sits flush with its ear's end.
- **Every style fits the camera.** A floating bar dips round it and follows
  the screen's rounded corners, a flat bar ends level with it, and Center can
  sit on either side of it. Highlights in a rounded corner round with it. The
  notch's height can be set too, and every panel's camera is now measured on
  Apple's artwork.
- **Panels morph.** Moving from one widget's panel to another's in the same
  zone morphs the card into place, as under Omarchy's bar.
- **Quieter dots.** A zone's waiting widgets are marked by one small empty
  circle instead of three dots.

### Preferences

- **The Layout page is an exploded view of your bar.** On the bar, On demand,
  Hidden and In the tray are plates tilted back under the camera, split into
  the five zones. Enter or a click pulls a widget forward on a dashed line to
  its inspector.
- **The Groups page uses the same plates.** Each zone lists its groups with
  their widgets right under them. A group pulls forward to an inspector where
  its icon and name are the controls.
- **Look and Behavior replace the Bar page.** Two desks of strips, with
  numbers on flat faders. The real bar shows every change, so there is no
  preview to read.
- **One scale throughout.** Type, gaps and corners follow a single golden scale
  taken from your theme. A switch lays the pages flat if you prefer them that
  way (Behavior > Pages in perspective).

### Keyboard and motion

- **Icon by icon.** The cursor reveals the indicators, and the keys walk their
  icons and Workspaces' one at a time. Enter presses the one under the cursor.
- **Esc cancels a drag** on the bar in the keyboard mode, and on the Layout and
  Groups pages.
- **Powerbar follows Hyprland.** With its animations off, Powerbar stands still
  too, and the key legend fades at your layer-fade speed and curve.

### Fixes

- A double click on the bar no longer opens Omarchy's wallpaper selector.
- Turning blur on or off with a card showing no longer ends the shell.
- Widget panels open at the bar's edge on current Omarchy builds, not over the
  bar.
- Hover cards no longer stick after a quick pass, or close by themselves with
  the pointer at rest.
- A clicked drawer or menu closes on its own 1 s after the pointer leaves, and
  a click on a window closes it and reaches the window.
- A panel opened from a group menu or a drawer takes the mouse again.
- Dragging out of menus and drawers keeps the icon under the pointer and the
  drop place right, on empty workspaces too.
- A shortcut changed while an earlier change was still being written now
  reaches Hyprland.

<details>
<summary>Every change in this release</summary>

- A shelf and its bar surface now share one border: the bar's line across the join is gone, and the shelf's border runs on from the bar's, on every join and screen edge. On a translucent bar the line still shows through. A flat bar's shelf has no border, as the bar has none.
- The Layout and Groups pages show the Clock's clock icon again, not the first letters of the day ("Tu"). Any wide widget that draws only words gets its stock icon.
- The key legend on the Look, Behavior and Tuning pages is down to two lines: the focused control's own keys, then the page's until there are two. The other lines are gone; their keys still work.
- No more warnings: the binding loop at startup on a machine with no camera file, and the error when a drawer opened after On demand went from menu to drawer.
- The README's hero and screenshots show the current look: a floating bar with its menu open in front of the Preferences Layout page, and a new gallery.
- On the notch and in shelves, the bar's corners go square only where the drawer really joins them. Every open shelf or notch drawer squared both, so an ear's outer corner went sharp with a menu nowhere near it (DEMAND-122).
- On the notch, a drawer that runs past its ear under the camera now curves into the band on that side too, instead of showing a round corner with a sharp sliver of wallpaper above it: the ear's black runs on through the camera and the other ear (ZONE-88).
- A shelf that would stop just short of its surface's end, flush at the other, now runs on to it, and one that would stop just past it runs on until both curves have their full radius. Before, the join was a small nub (DEMAND-121).
- A widget's card no longer stays on the bar after the pointer has left. Crossing a widget quickly (to another zone and back, or off the screen) could leave its card showing until another card came and went. A card now draws only once it is really up (LOOK-154).
- On the notch, a zone's menu now hangs flush with the end of its ear nearest the dots, and it and the ear are drawn as one surface. The ear's corner goes square where the menu is flush with it or runs past it, and where the ear runs on, the menu curves into it with the ear's own radius. Before, the menu hung from under the dots with small fixed shoulders whatever the ear did: a step where it ran past the ear's rounded end, and a nub where it almost lined up with it (ZONE-88).
- On demand has a fourth display, On a shelf (`powerbarOnDemand: "shelf"`). It works as In a drawer does, but the drawer is no longer a separate island floating under the bar. It comes out of the bar as one surface with it, in the bar's colours, with reverse-rounded corners where it joins and the bar's corner squared where it runs flush or past the bar's end, and it slides out of the bar as the notch's drawers do. It is a separate option so its look can be tuned on its own (DEMAND-120 to DEMAND-125).
- Bar: on a screen with rounded corners, the highlight, the keyboard cursor and the drop outline of a widget in the bar's rounded corner now round with that corner, keeping an even gap to its curve, instead of poking a square corner into it (LOOK-150).
- Preferences: dashed outlines (the tray, "Not in a group", the "+" rows, a hidden group's face) have clean, matching corners. Each corner is one solid piece and each side gets whole dashes spaced evenly, so no corner starts mid-dash. The branch lines under a group are smooth on the tilted plate: one line per group, antialiased, instead of short pieces that stepped.
- Preferences: a dimmed fader's knob no longer shows the track and its marks through it.
- Preferences: switching pages pushes a pulled-out inspector back, on the Layout and Groups pages, so coming back to the page the arrows walk the board again instead of the inspector's controls.
- Groups page: Tab and Shift+Tab go from plate to plate (the groups, then "Not in a group"), the cursor and a lifted widget with them, as they go from layer to layer on the Layout page; the legend says "tab shift+tab Next layer, or back" on both plates (PREFS-117).
- Groups page: the branch lines under a group start at the face's bottom edge and each tick ends on its widget's edge, with no gap before the widget and no overlap into the face.
- Groups page: Shift+Down on a widget past its zone's last group takes it out to "Not in a group", the way Shift+Up from there puts one in the chosen group. Before, the step stopped at the "+" and nothing happened (PREFS-117).
- Preferences: the key legends are shorter. Lines for plain cursor movement (h/l, j/k) are gone, since moving the cursor is obvious; the arrows get a line only where they do more, drawn in one keycap (←↑→↓) as the bar's keyboard mode draws them. A lifted widget reads "←↑→↓ Move it" and Shift's move one "shift+←↑→↓ Move it", whatever the layer or zone, instead of two lines; Tab lines show Tab and Shift+Tab. The keys themselves are unchanged: h/j/k/l and the arrows still work everywhere, and Shift+Tab walks back. With fewer lines, the legend's band on the Layout and Groups pages is shorter, so the plates get more room (PREFS-103).
- Groups page: the inspector now comes out only when you pull a group forward, as a widget is on the Layout page: Enter on a face or one of its widgets (focus goes in and stays until Esc), a click on either, a new group, or Edit group on the Layout page, which now sits at the foot of the group's first strip there. Esc pushes it back (PREFS-116, PREFS-117).
- The inspectors' Dissolve and Edit group outlines are only as wide as their label.
- Preferences: both inspectors (a widget's on the Layout page, a group's on the Groups page) are now small desks of three strips, walked with the same keys as the Look and Behavior pages: j/k down a strip and on, h/l to the same row of the next strip, Tab to the next strip. Every layer and every zone square is its own stop, so the cursor lands on the zone you will choose. Enter on a widget starts on its shortcut when it can have one; Tab into a group's starts on Show, or on its name while it is still "New group". The card keeps one height as the cursor moves (PREFS-26, PREFS-101, PREFS-116).
- Groups page: the group's face in the inspector is now the control. Its icon and its name, drawn in the bar's colour and font, are two stops; Enter on the icon opens the icon picker, Enter on the name edits it in place. The separate Name field and Change icon button are gone (PREFS-40, PREFS-44).
- Groups page: the chosen group is now pulled out of its plate like a widget on the Layout page: a tilted copy of its face over the inspector and a dashed leader back to its place (PREFS-116). Dissolve stands on its own under the inspector's strips, at the right, and after a dissolve the cursor goes back to the faces instead of resting on the next group's Dissolve. Count from and Urgent from are rows in the inspector, enabled while the cursor is on one of the group's widgets (PREFS-83).
- A widget's shortcut in the inspector now puts its keycaps on a line under its label, so a long combination no longer runs past its column.
- On the notch, a widget held on the dots left of the camera now opens their menu under those dots; before, the menu opened under the dots right of the camera (DRAG-16).
- Works with Omarchy r7569 and later, which removes `ScreenMoveRemap`. Powerbar v0.9.6 used it, and its bar fails to load on those builds. Powerbar now keeps its own remap for a screen that moves within the layout (LOOK-151).
- A widget's hover card no longer closes a moment after it shows when the pointer rests perfectly still on the widget; the card's surface now stays mapped, empty, between cards, on every bar edge and in drawers and menus (LOOK-153).
- The key legend now fades in and out at your Hyprland layer-fade speed and curve (`fadeLayersIn`, `fadeLayersOut`, or the `fade` they inherit), re-read when Hyprland reloads its config; it had used a fixed 180/120 ms since its surface stopped being mapped each time (KEYS-32).
- A widget dragged out of a menu or a drawer and held on a group icon, or on any widget past the moment its card would show, now keeps following the pointer and drops where you release it; before, the widget's card opened under the pointer, took it, and the drag ended, the widget gliding back on release (DRAG-78).
- Dragging a widget to the end of a menu, below its last row, now outlines a whole row there; before, the outline was cut to two short lines a bar thick, the end gap being only as wide as the bar is thick (DRAG-17).
- The drop gap now opens under a dragged widget in the bar's end zone (Right, and Left of center) too: before, over the first half of each widget there the gap opened a whole cell short of the pointer, towards the bar's start, as when bringing a widget out of a menu onto a right or bottom zone. Moving along a zone the gap now trades places with the widget you drag onto, in every zone (DRAG-10).
- Dragging a menu row by its name now carries its icon under the pointer, and the drop gap follows the pointer; before, the icon and its gap trailed the pointer by as far as the press was along the name.
- Turning blur on or off with a card up or held on a left or right bar no longer ends the shell; the earlier fix covered top and bottom bars only.
- A widget dragged off the bar on an empty workspace no longer drops at the edge of the bar after a moment while the button is still down; Hyprland lets go of the press as the pointer leaves the bar there, and that release now cancels the drag, the widget gliding back (DRAG-77). While a drag lasts the bar also keeps the pointer over its strip and the slack below it, so a release there lands on the bar with or without a window under it (DRAG-23).
- In the keyboard mode the indicators the cursor on Clock revealed now stay revealed until the mode ends, on every bar edge (KEYS-88); before, they closed as soon as the cursor left the centre unless the bar counted itself hovered, which a top or left bar does during the keyboard mode with the pointer elsewhere until the pointer moves (Hyprland hands the grabbed bar the pointer at 0,0), so a left bar and a right bar differed. On a side bar with too little room the revealed indicators give way behind dots with their count, now on the right bar too.
- Turning the background blur on or off while a name card or tooltip was showing (or for a moment after it went, as after leaving the keyboard mode) no longer makes the shell exit and restart with a Wayland protocol error, losing the change; the card now comes back once the bar is mapped again (LOOK-152).
- An icon dragged out of a menu or a drawer now keeps the spot you pressed under the pointer, and its drop place follows the pointer (DRAG-3); before, it was offset by the distance the pointer had moved before the drag began, and a menu row's drag started twice, the first one ending at once and queuing a settings write.
- A widget inside a group whose own visibility is On demand no longer makes its zone's widgets give way when it has activity; it is drawn in its group, not on the bar, and another widget of that zone revealed at the same time now gets the room.
- During a drag out of a drawer, an always-shown widget that gets room on the bar again while the drawer still draws it is treated as in the drawer everywhere until the drawer lets it go; before, its place on the bar already lit on hover, took clicks and showed its drop marks, while the keyboard mode and tooltips treated it as in the drawer.
- Switching from one widget's panel to another's in the same zone (a click on the other widget, or Left/Right in a panel) now morphs the card into the new panel's place, as under Omarchy's bar, for Omarchy's widgets and third-party ones alike; before, the old card closed and a fresh one grew in (INTEG-159).
- Frame log (`powerbarFrameLog`): the wait from an event to its motion's first frame is now reported as `startup=` on the `PB-FT` line (and `startup dt=` on the timeline when over 25 ms) instead of as a long frame, so `long=` counts only stutters during the motion. Each motion's nominal time now comes from its animation's own duration: a drawer on a bar is timed at 160 ms open (was 200), the strip and drawers on the notch at 220/140 ms (were 180/130 and 200/110), an inline expansion at 120 to 200 ms open and 280 ms closing (was 260 both ways), and a drag at its make-way time (INTEG-146).
- The ids Powerbar gives a widget another program adds (and a first start's marks) now wait until you leave the bar, like every other settings write, and go in one write with Powerbar's other repairs to that config; before, `omarchy bar put` or a widget install was followed at once by a second full write of shell.json and its stall, even with the pointer on the bar (INTEG-158).
- The digest `omarchy-shell powerbar build` answers now also covers `notch-panels.json` and the compiled shader, so `tools/build-check.sh` calls a shell stale when either changed since it loaded.
- The room the bar keeps for a long menu goes back 3 s after the last menu closes; before, the bar's surface stayed nearly screen-tall for the rest of the session, and the bar's motion redrew all of it.
- On a side bar the card's surface no longer shrinks and grows with each card's words while it is shown, so cards change words without a resize.
- Preferences' open fade and the page slide now start once their first frame is painted, so both are seen from the start; before, building that frame took most of the motion's time and the card popped in or the page jumped halfway.
- `omarchy-shell powerbar newGroup` refuses a name over 80 characters, as `setGroup` does, instead of cutting it; group and widget edits from the command line answer an error when the change was not saved instead of `ok`.
- A shortcut change is no longer taken back because a config error `bindings.lua` already had moved to another line when Powerbar's block was written.
- The arrangements the retired zone modes kept stay in shell.json until their copy in the cache folder is made, as the warning says; before, a failed copy was followed by the next settings write deleting them.
- With Center set left of the camera (`centerSide left`), a screen without a camera keeps the Center box's on-demand widgets behind Right of center's dots, as it should (ZONE-96); before, it counted them on the other side's dots. Beside a camera, the box's on-demand widgets now also draw at the dots they are counted on (ZONE-26).
- `omarchy-shell powerbar get centerSide` answers the side the Center zone takes by a camera notch instead of `null`.
- Keyboard page: a shortcut removed, restored or taken while the previous change was still being written to Hyprland is now bound too; before, it was saved in the settings but never reached `bindings.lua`, and a refused earlier change could put back the wrong shortcuts.
- Groups page: a group name, badge count or urgent property typed without Enter is saved to the group or widget it was typed for when you click another one; before, the click selected the next one first and the text was saved there.
- Widget panels open at the bar's edge again instead of over the bar. Omarchy now measures a panel's place from the bar's size, not from the bar window, and Powerbar still corrected for the window's drawer space, which pulled every panel up onto the bar; it now corrects for whichever measure the installed Omarchy uses (INTEG-157).
- Preferences follows one golden type, spacing and corner scale on every page, the inspectors included: four text sizes from the theme's base size on golden line heights, three text strengths, gaps of 2, 3, 5, 8, 13, 21, 34 and 55 px by how closely things belong together, every control 25 px tall, and corners stepped down from the theme's rounding (square on a square theme). Inspector switch rows and choice chips now match the desks, desk chips drop to the caption size before cutting a word, and the name tip is a small floating surface (PREFS-133, PREFS-134).
- With Hyprland's animations off (`omarchy toggle animations`) Powerbar no longer animates either, as Omarchy's own widgets do; its own Animations switch still turns motion off on an animated desktop, and its caption says why nothing moves while Hyprland's are off (INTEG-21).
- The Look, Behavior and Tuning pages now share the Layout page's spacing and type: strips have a tile's 8 px padding and sit 8 px apart, controls are 4 px apart, rows are a chip's height with 4 px of padding, the marked area of a row, fader or row of chips reaches 4 px out, strip captions are the layer captions' size, and shortcut labels are regular weight like the other rows (PREFS-124, PREFS-125, PREFS-129).
- A fader's tick marks and its default mark are now one height on every page, told apart by strength; before, sliders with few steps showed short ticks and the rest only a tall default mark (PREFS-60, PREFS-127).
- The key legend's labels start at the same line on every page; before, each page's key column was as wide as its own widest keys (PREFS-103).
- Groups page: the pool's filter opens with / while walking the groups and widgets (not from the group inspector), or a click on it, and takes the keys while open; Esc in it clears it and goes back to where you were, Enter or Down goes to the matches, and Esc in the pool now closes Preferences as everywhere else instead of looping between the pool and the filter. Letters typed in the pool no longer start a filter, and the legend shows / (PREFS-42).
- The Look, Behavior and Tuning pages now look like the Layout and Groups pages in their small details: the cursor's row, shortcut row or chip takes the Layout chip's focus fill and focus ring instead of the stronger selected fill with an accent edge, rows take the chip's corner radius, a switch row, a group of pick rows, a row of chips and a fader are all marked the same way, their area in the focus fill with the focus ring round it (the cursor's pick row, chip or knob still marked inside), rows, faders and rows of chips stay down (the Tuning page's Controls rise switch lifts them for comparison), row labels are regular weight like chip labels, hovered rows take the chip's hover fill, the fader's focus ring is in the focus colour, and the strip the cursor is in no longer draws an accent outline: its lift alone says where the cursor is, as a tile's does (PREFS-125, PREFS-127 to PREFS-129).
- The raised chip on the Layout and Groups pages (the cursor's, and the one pulled out to the inspector) casts one flat shadow band in its shape, like the slabs' edges and the inspector's shadow, instead of six blurred rings that banded and shimmered as the chip rose and fell; and a chip or tile the cursor leaves drops at once with its shadow instead of settling over 120 ms, and its fill and growth go in the same frame (the chip's colour no longer fades over 90 ms), so a fast cursor leaves no trail of dimming shadows or grey chips behind it; the lift still glides up (PREFS-104, PREFS-125).
- A drawer, group drawer or menu opened by a click now closes on its own 1 s after the pointer has left it and the bar (the exit grace), and keyboard focus goes back to the window that had it; before, it stayed until Esc or a click outside. A key pressed in it makes it a keyboard drawer again, which keeps no timer. In menu mode, leaving a group's icon now starts its drawer's grace too (DEMAND-104, GROUP-36).
- The cursor's tile on the Layout and Groups pages, and the cursor's strip on the desks, now rises 10 px instead of 5, its dark edge reaching down to the line it rested on as one block, so the lifted card stands apart from the ones lying flat; the edge is now only the band under the card, half a pixel in from each side, so it no longer peeks out along the card's sides under the tilt; the shadow band under a raised chip, row, fader or chip row is cut the same way, so it no longer shows past the ring along the sides (PREFS-104, PREFS-125).
- The strip the cursor is in on the Look, Behavior and Tuning pages rises off its plate like the cursor's tile on the Layout and Groups pages; the rise now lives in the shared tile (ZoneTile), so every card lifts the same way (PREFS-104, PREFS-125).
- The camera's black cap on the Layout, Groups, Look and Behavior pages starts just under the Preferences card's outline instead of covering it, and the inspector's zone map draws its camera under a chosen or focused Center cell's border the same way (PREFS-24, PREFS-26).
- Preferences' tilted pages are their own switch: Behavior > Comes and goes > "Pages in perspective" (`powerbarPreferencesTilt`, default on, `preferencesTilt` on the CLI). Before, turning Animations off also laid every page flat (PREFS-70, PREFS-99).
- The Look page's Notch strip has a "Back to the camera's size" row above its faders: Space, Enter or a click puts both the width and the height back to the measured size in one write, and the row dims while they are there (PREFS-95).
- On the Look, Behavior and Tuning desks h/l now walk as one grid: at the ends of a row of chips (Scope, Text and icons, Screen edge) they go on to the same row of the next or previous strip, as they do from a switch or a pick row, entering a chip row at the chip nearest the way in; before, the row's ends swallowed them. Faders alone keep h/l for their value (PREFS-126, PREFS-128).

- Preferences' text, and the keycaps of the bar's key legend, no longer show blue and orange colour fringes: they are antialiased in grey, as the bar's own text is (PREFS-102).
- Esc cancels a drag on the bar while the keyboard mode is on there: with the button still down, the widget glides back, its gap closes and nothing is saved; letting go afterwards does nothing. Outside the keyboard mode the bar has no keyboard to hear it, and asking for one mid-drag would end the drag (DRAG-42).
- Behavior page: a shortcut whose keys are taken says so in two lines at most ("Super B already opens …"), instead of a caption that wrapped to four lines and stretched the Keyboard strip (PREFS-72).
- Groups page: a keyboard lift (Space) now shows the lifted widget or face over its landing place, as a pointer drag does (a face over its own row until it moves, then where it lands in the next zone), and a copy over a "+" no longer hides its highlight (PREFS-119).
- Groups page: a group moved to another zone and back (Shift+h/l, or the inspector's Zone) returns to the place it had there, instead of the zone's end (PREFS-117).
- Layout page: moving a widget past a group at its zone's end (Everything past the AI group) now works; it did nothing when the widget was the zone's last (PREFS-27).
- Omapop's mark shows on the bar, in drawers and in menu rows; it drew nothing (on Omarchy's own bar too), because its icon fills a loader the kit leaves without a size. Powerbar now gives such icons the icon canvas (INTEG-156).
- Drawers and menus over windows keep a minimum opacity: Look > Surface has a new "Over windows" fader (default 65 %), so with a clear or see-through bar the surfaces Powerbar draws beyond it (drawers, the menu and its submenus, the key legend and search, tooltips) stay at least that opaque. The bar itself is unchanged; 0 draws them as the bar, as before. Also `surface.overWindows` on the command line and `over-windows` in a theme's `powerbar.toml` (LOOK-150).
- A menu row for a widget that draws a count beside its icon (omabox's box count) now shows the icon in the icon cell and the count at the row's end, instead of the count running into the name; in a drawer strip and on the bar its cell now makes room for the count, which was cut in half.
- A double click on the bar no longer opens Omarchy's wallpaper selector. A step to or from glassy remaps the bar, and Hyprland handed the pointer to the desktop until it moved, so the next double click went to the wallpaper; the bar now waits for the pointer to leave before it remaps (the blur shows then), and so does the remap when its screen moves within the layout (LOOK-151). On the notch, a double click on the camera cycles the background too instead of reaching the desktop (LOOK-127, LOOK-133).
- The "Center" caption beside the camera on the Layout and Groups pages answers the pointer like its dot: resting on it lights the dot, and a click or a drag on it swaps Center's side (PREFS-105).
- On the Layout page, the cursor on a hidden widget (or a tray icon) no longer lights its zone's column on the layers above, inspected or not; k out of the slab still lands in the widget's zone (PREFS-99).
- The key legend at the bottom left of the Layout, Groups, Look and Behavior pages is written in the same size as the captions under the strip titles (PREFS-103).
- **The Bar page becomes two desks, Look and Behavior.** Preferences now have four pages (1 Layout, 2 Groups, 3 Look, 4 Behavior; `preferencesPage 3` and `4`, above 4 Behavior). Each is one of the Layout page's tilted plates under the same camera, its strips side by side, the camera's shade falling on those under it, and no bar preview: the real bar shows every change. Look holds Style (the styles as pick rows and the Screen edge as a row of chips), Size, Shape, Surface, Shadow and, on a notched screen, Notch; its numbers are faders lying flat at the strips' bottoms, name at the left and value at the right (h/l, Shift for five, Home/End, Backspace back to the theme's value, Enter, Esc, a drag or the wheel when focused). Behavior holds Comes and goes, On demand and Keyboard as rows with a caption each. On both pages j/k move the cursor and h/l move a value: j/k down a strip and on, h/l a fader's value, chip to chip on a row of chips, else the same row of the next strip; Tab to the next strip; the keys are a legend at the bottom left. The first start's notification and `preferencesKeyboard` open Behavior at the Bar keyboard row; Hyprland's gaps are no longer read and the placement graphic and the Notch Reset button are gone. The tilted desks draw through one multisampled layer, so no edge on them steps (switches, rows, chips, keycaps, fader ticks, hairlines), and a chosen pick row's dot sits in the middle of its ring (PREFS-124 to PREFS-131).
- **The Groups page is two of the Layout page's plates.** The same camera, from the same place and with the same arguments, over two tilted plates drawn by the same parts as the Layout page: "Groups", the bar layer's plate with each zone's tile listing its groups' faces where the bar puts them (on the bar tinted, on demand with a ring, hidden dashed; always named), every group's widgets indented right under its face on a branch hairline, room for eight rows with more scrolling inside the tile, and a "+" row under them; and "Not in a group", the widgets in no group as one slab in bar order, with its filter. The Center dot beside the camera works as on the Layout page. j/k walk down a zone's list, every widget on the way, and on to the slab; h/l go to the same row in the next zone, so nothing is hidden and nothing swaps. A widget is picked up with Space or a drag and dropped at any group's gap, on the slab or on a "+" (a new group there, with it as the first member), Esc putting it back, mid-drag too; Shift with h/j/k/l moves it a row or a zone at once. A face moves zone with Space then h/l, Shift+h/l or a drag, and past the next group with Shift+j/k; its layer is set in the inspector. The chosen group's inspector sits at the bottom right with its name, how it shows, its layer, zone, icon and shortcut, and the badge sources of the widget under the cursor; the keys are a legend beside it (PREFS-109 to PREFS-123).
- The camera on the Layout, Groups, Look and Behavior pages no longer pours a beam through the plates: its black cap ends in a torn paper edge a little above them, with the paper's lighter core showing along the tear and a soft shade falling a short way under it, over the gaps and the Center tiles alike (one fragment shader, the cap's sides where they were; PREFS-24). With `"powerbarTuning": true` on the bar in shell.json (no Preferences switch, like the frame log) Preferences gain a fifth page, Tuning, its tab at the header's right: the numbers behind the look as faders under the camera (the cap's tear, fringe and shade), moved live and kept in `~/.cache/powerbar/tuning.json` while the page is there, plus the frame log switch; off, the shipped defaults draw (PREFS-132, INTEG-155); a shade spread past the cap's sides falls on every page's tiles and strips alike. The Center leader is one accent dash all along (PREFS-105), and the inspector's leader points at the window's edge when its chip is scrolled out of view (PREFS-101), and an empty zone tile under the cursor no longer draws an outline: its name reads bold; the slabs keep theirs (PREFS-27).
- A raised zone tile takes its edge with it, so every tile's edge reads the same (PREFS-104); the Preferences focus ring is a hairline with 5 px of room, in the theme's shape (PREFS-108); the inspector's zone map is square on a square theme (PREFS-26).
- In the Layout page's inspector, Tab and Shift+Tab walk its controls (Layer, Zone, Shortcut, Peeks on activity, Group) and wrap round inside it instead of leaving it, and the legend names each control's own keys; the Group dropdown opens above itself, in view, instead of below the window's edge; the Layer list's own j/k line is gone, the legend shows it (PREFS-26, PREFS-101).
- The Layout page's Hidden layer is one slab in bar order instead of five near-empty zones: a hidden widget keeps its zone, which the inspector shows and Shift with h or l changes; h and l walk along the slab (and the tray's), j and k go by rows, x on a hidden widget brings it back (PREFS-107).
- **The Layout page is an exploded view of the bar.** Preferences are now
  a page under the bar: a rounded sheet a small gap off the screen's edges
  and off a floating bar's border, its top in the same place whatever the
  bar's style but one (the Notch style on a screen without a camera, a
  taller bar, moves it down to keep the same gap). On the bar, On demand, Hidden and the tray are
  plates tilted back in perspective, each with its name, its five zones (Hidden
  and the tray as one slab each) as
  tiles of one width mirrored about the screen's middle (Center under the
  camera on a notched screen, its black cap torn a little above the
  layers on Center's own lines), and the widgets as small chips.
  Enter or a click pulls a chip forward on a dashed leader to an inspector
  at the front, where its layer (j/k), zone, shortcut, activity peek and
  group are set; Esc pushes it back. The keys are a legend at the bottom
  left, beside the inspector, in small text. Resting the pointer on a chip shows its full
  name and id. h and l change zone; j and k walk a zone and carry on into
  the next layer, with or without a chip picked up; Shift with h or l
  moves the chip to the next zone at once, Shift with j or k to the same
  zone on the next layer at once. Esc puts a picked-up chip back, during a
  pointer drag too. The cursor's chip and its tile rise a little off
  the layer. A layer that gains or loses a chip only grows or shrinks
  downward: its top edge and what sits near it stay put. The layers share
  the page between the header and the legend, so the legend and the
  inspector never move: a layer gets the height it needs while the layers
  fit, else each starts at its name and one row and the rest is shared out
  fairly; a zone with more rows than its layer has then scrolls inside its
  tile, with a hairline thumb and faded edges, by wheel, keys or a drag held at
  its edge. With animations off the layers lie flat.
- **Center can sit left of the camera.** On a notched screen the Center
  zone's widgets sit beside the camera, on the right until now. A dot beside
  the camera on the Layout page (or `powerbar set centerSide left`) moves
  them to the left; they come next to the camera on either side.
- **A zone's dots are a small circle.** With five zones a bar could carry
  five sets of three dots; each zone now marks its waiting widgets with
  one small, quiet empty circle, on horizontal and vertical bars alike,
  and the drawer mode's zone button shows it too.
  It takes the same space and opens the same menu or drawer.
- **The Left of center menu opens on hover.** Resting on its circle no
  longer reveals the indicators, which slid the circle away and the clock
  under the pointer, so the menu closed at once and a click opened the
  clock instead.
- **Menus show Crash Desk's and Omapop's icons.** A widget whose text is an
  icon and a count (Crash Desk) shows the icon in the menu's icon cell and
  the count at the row's end; Omapop's drawn mark counts as an icon.
- **On demand in a menu.** Preferences > Bar > On demand > Show them has a
  third choice, In a menu: each zone's dots open a menu of its On demand
  widgets with their icons and names, walked with the pointer or the keys.
  An On demand group is a row that opens its widgets in a submenu. On the
  notch the menu slides out under the ear's dots (`powerbarOnDemand: "menu"`).
  A widget whose icon is a picture (Reprieve's mark) shows it in the icon
  cell, as group menus now do too.
- **A floating bar wraps the notch.** On a MacBook's notched screen the
  floating bar dips round the camera, the same gap off it as off the
  screen's edges, with its border and shadow following the cutout. Its top
  corners follow the screen's rounded corners, as the outer islands' do in
  the Islands style. A small bar grows there to keep a band under the
  camera. A bar on the left or right edge rounds its top corner on the
  screen's edge the same way.
- **Five zones.** The bar's zones are Omarchy's sections: Left, Left of
  center, Center, Right of center and Right. Center sits over the middle of
  the bar, or first right of the camera on a notched screen. Preferences >
  Layout shows the five as columns sized like the bar, with the camera
  between Left of center and Center; it turns for a side bar, and picks the
  screen to picture when one has a camera and another not. A widget's Zone
  is a small map of the bar.
- **Notch is a style.** Preferences > Bar > Style offers Notch on a MacBook:
  black ears on the notched screen's top edge, islands elsewhere. The bar
  can now move to another edge in it.
- **Zone modes are gone.** Three zones, Two zones, "Pinned to screen center"
  and "Keep at screen center" make way for the five zones. Your layout is
  read into them once: the pinned widget becomes Center, what was before it
  Left of center, what was after it Right of center; a notch layout's zones
  become Left and Right of center. The arrangements each mode kept are
  copied to `~/.cache/powerbar/zone-layouts-<date>.json` before they leave
  `shell.json`. `set zones` and `set centerAnchor` say what replaced them;
  `setWidget` takes `centerBegin` and `centerEnd` zones and drops `centered`.
- **Older Omarchy.** Where Omarchy's bar has only left, center and right,
  Powerbar writes those three, Center holding one widget (the one Omarchy's
  bar centres), and keeps the split beside them.
- **Omarchy's new bar sections.** Widgets Omarchy places in `centerBegin`,
  `centerEnd` or its tray drawer show on Powerbar again. Omarchy puts every
  newly installed widget in `centerEnd`, so these used to vanish. Powerbar
  saves the layout in Omarchy's shape, so the stock bar reads it the same way.
- **Notch height.** Preferences > Bar > Notch has a height slider next to
  the width (`omarchy-shell powerbar set notchHeight N`), defaulting to the
  detected height. The tile now shows on any machine with a notched screen.
- **Indicators under the keyboard.** The cursor on the indicators reveals
  them, and the keys along the bar walk their icons (and Workspaces') one
  by one before moving on; Enter presses the one under the cursor. Their
  highlight no longer lands on a folded icon beside the widget.
- **A flat bar fits the notch.** On a notched screen a flat top bar, large
  or small, is exactly as tall as the camera, so it ends level with it. Both
  draw the same there: the large bar's spacing, with highlights sized to the
  strip. Other screens keep the bar's own size.
- **Expansions stop at the notch.** An inline
  expansion that would run over the camera opens its drawer instead, as a
  second island under the bar, the way it does when the bar is full.
- **Activity peeks while the bar is off.** With the bar switched off
  (Super+Shift+Space), a widget that changes still comes out alone on its
  badge, as on an autohidden bar. Show on widget activity now applies with
  or without Autohide.
- **Tray icons on the bar.** Preferences > Layout has an In the tray shelf
  with the icons in Omarchy's tray. Drag one onto the bar, On demand, Hidden
  or into a group and it leaves the tray and works as a widget, with the
  tray's click, right-click menu and scroll. Drag it back and the tray shows
  it again. On Omarchy's own bar such an icon stays hidden in the tray, where
  its Manage list can bring it back. While its app is not running, drawers
  and menus leave it out, as the tray does.
- **Esc in the keyboard mode works beside Plume.** A widget's window-wide
  shortcut (Plume 1.0 binds Esc for its settings inside its bar widget) took
  Esc before the mode saw it; the mode now keeps its keys while it has them.
- **A group's icon closes its member's panel.** With a member's panel open
  from a group menu, clicking the group's icon closes the panel and brings
  the menu back, instead of the panel sliding to the screen's left edge. A
  drawer that closes any other way closes its member's panel with it. A
  click on a group icon whose menu the pointer had opened now keeps the menu
  open, as it does from rest.
- **A member's panel takes the mouse again.** A panel opened from a group
  menu or a drawer the click had opened (Audio's, say) worked only from the
  keys: the bar kept the keyboard for the drawer underneath, and Hyprland
  sent the pointer there too.
- **A click on a window closes a clicked menu.** A group's menu or a zone's
  On demand menu opened by a click held the keyboard so tightly that a click
  on another window went nowhere and the menu stayed. It now holds the keys
  as the keyboard mode does: the click closes the menu and reaches the
  window. A click right as the pointer reached the dots no longer opens the
  menu for hovering only.
- **The notch measured on Apple's artwork.** Every notched MacBook panel's
  camera and screen corners in `notch-panels.json` now come from Apple's
  product bezel images, which draw the screen pixel for pixel. The camera is
  a little wider at the top edge than macOS reports (191 instead of 185 at
  scale 2 on a 14" Pro: its shoulders flare out 3 px a side), with rounder
  bottom corners, and the 15" Air's is 6 px narrower than the guess it had.
  Each panel also lists the radius of the screen's top corners.
- **Reset the notch's size.** Preferences > Bar > Notch has a Reset button
  while the width or height is set by hand; it goes back to the measured
  size. Before, only Backspace on a slider could.

</details>

## 0.9.6 — 2026-10-17

Private folders for existing installs, from the marketplace review.

- **Folders an earlier version made are closed too.** On every start
  Powerbar makes its cache and icon folders 0700 and the files in them 0600,
  so an install from before 0.9.5 needs no `chmod` by hand.

## 0.9.5 — 2026-10-17

Private widget images, from the marketplace review.

- **Powerbar's folders are private.** The widget images Preferences keeps
  (they can show a window title or other private text), `faces.json` and
  `glyphs.json` are written in folders Powerbar now makes 0700, so no other
  user can open them; the icons you add to groups are 0600 in 0700 folders.
  Folders an earlier version made keep their mode; this closes them:
  `chmod -R go= ~/.cache/powerbar ~/.local/share/powerbar`.

## 0.9.4 — 2026-10-15

A new description.

- **One line says what Powerbar is:** "A replacement bar for Omarchy with
  drawers, in-bar expansion, notch support, configurable visibility, a
  sophisticated keyboard mode, autohide and a polished Preferences window."
  It is the plugin's description and the tagline in `preview.jpg`.
- **README:** the intro says the two shortcuts are offered in a notification
  on the first start, no longer bound.

## 0.9.3 — 2026-10-15

The marketplace preview, redrawn.

- **A 16:9 preview on the theme's own colours.** `preview.jpg` is now the
  marketplace card's shape and uses no wallpaper: Powerbar on nord, laid in
  as a screen on a gradient of nord's colours. The catalogue's card crops
  take only gradient.
- **README:** the install section says the shortcuts are offered, not bound,
  and the gallery credits Omarchy for its themes and wallpapers.

## 0.9.2 — 2026-10-15

Ready for the Omarchy plugin marketplace: Powerbar asks before it binds a
key, and a security pass.

- **Shortcuts are offered, not bound.** On its first start Powerbar no
  longer writes Super+B and Super+Ctrl+/ into `bindings.lua` by itself. A
  notification offers them (or names what already holds them) and stays
  until you dismiss it; click it and Preferences opens at Bar → Keyboard on
  the keyboard mode's shortcut, where Enter takes it. New command:
  `omarchy-shell powerbar preferencesKeyboard`.
- **Names are shown as written.** A group or widget name that holds markup
  is shown as plain text everywhere, never read as rich text (which could
  load an image from the network).
- **Group images are local files.** A group's own icon is an absolute path to
  an `.svg` or `.png`; a URL is refused by `setGroup` and dropped from the
  config. Imported and pasted icons are read once, capped at 512 KB, with a
  timeout.
- **Safer shortcut writes.** The block in `bindings.lua` is written through a
  fresh temporary file, so a link planted beside it can't redirect the write;
  an old `powerbar.lua` is removed only when Powerbar wrote it; names with
  control characters can't break the block.
- **Nothing writes while the bar goes away.** Switching to another bar (or
  the shell reloading) no longer logs "canWriteConfig is not a function", and
  no late change can reach `shell.json` or `bindings.lua` after Powerbar is
  replaced.
- **README and screenshots** checked against this version, with four new
  wide captures on stock themes. The Omarchy version badge is gone; Powerbar
  was tested on Omarchy 4.0.4 and the next version's development build.
- **For developers:** the agent skill and the offscreen bench now live
  outside the plugin; `SECURITY.md` says how to report a vulnerability.

## 0.9.1 — 2026-10-14

Saving waits until you leave the bar, and the key legend lines up again.

- **Saving waits until you leave the bar.** Omarchy freezes the shell for a
  moment whenever the config is written, so a change made at the bar (a
  drag, a keyboard drag, a menu action) is now saved once the pointer and
  the keyboard mode have left the bar and its drawers, instead of 300 ms
  after each drop. The bar shows the change at once as before; staying on
  the bar, it is saved after 20 s.
- **Key legend lines up again.** The arrow keycaps in the keyboard mode's
  strip were taller than the others and pushed the row out of line; every
  cap now has one height and its text sits on the same baseline as the rest.

## 0.9.0 — 2026-10-14

Drag widgets from the keyboard: Shift with the arrows.

- **Drag from the keyboard.** In the keyboard mode, Shift with the arrows
  (or Shift+h j k l) moves the widget or group icon under the cursor one
  place along the bar, and the cursor goes with it. Past a zone's end it
  moves into the next zone; onto the dots it goes On demand and the zone
  opens with it; inside an expanded zone it moves along the run, and out of
  the run it's shown again. In a drawer or a group's menu it reorders the
  members. Shift with the into and out keys moves a widget into an open
  zone drawer and back onto the bar. Every move glides, the drawer stays
  open, and the config is saved once you let go of Shift, so a widget
  swept along the bar never stalls. The key strip and the `?` sheet list
  it.
- **A widget passes its own group.** Shift+Left on a widget right after
  a group icon now moves it past the group. Before, nothing happened,
  though Shift+Right past a group worked.

## 0.8.2 — 2026-10-14

The drop outline glides from gap to gap while you drag.

- **The drop outline slides.** Dragging a widget along a zone or a drawer, the
  outline of where it will land now glides from one gap to the next, as the
  hover highlight does, instead of shrinking away in one gap and growing in
  the next. Where it first shows it fades in at its full size.

## 0.8.1 — 2026-10-14

A ready-made layout for two zones and the Notch on a fresh install, and
highlights that hold up on a see-through bar.

- **Highlights hold up on a see-through bar.** Hovering or walking the bar
  over a clear or glassy background now draws a deeper highlight (35% on a clear
  bar), where it used to all but vanish over the wallpaper.

- **A ready-made two-zone and Notch layout for a fresh install.** On Omarchy's
  stock bar, the first switch to two zones or Notch now lays the widgets out
  as a finished arrangement: menu, workspaces, indicators, updates, weather
  and agents on the left; Bluetooth, network, audio, power, monitor,
  keyboard layout, clock and tray on the right. A three-zone layout you've
  changed is still split at the clock as before.

## 0.8.0 — 2026-10-14

Zone modes, with a Notch mode that grows the bar out of a MacBook's camera;
activity peeks that bring out just the widget that changed; drawers one size
on every bar; and Powerbar kept working with Omarchy's glassy background and
Qt 6.12.

- **Zone modes: three zones, two, or Notch.** Preferences > Layout now has
  three modes, and each keeps its own arrangement (where each widget sits,
  in what order, and whether it's on the bar, on demand or hidden). Switching
  back finds a mode as you left it. Two zones drop the centre: everything sits
  left or right of a gap one notch wide (Bar > Notch > Notch width; 185 px by
  default). The first time you use a two-zone mode, the centre splits at the
  clock, and the clock and keyboard layout move beside the Preferences button.
  `omarchy-shell powerbar set zones three|two|notch`.
- **Notch**: on a MacBook screen Omarchy describes as notched
  (`display-cutouts.json`), two black zones grow out of the camera. They are
  shaped at their outer ends like the camera itself (its shoulders at the
  top, its corner radius below, whatever the rounding setting), and the bar
  is always
  exactly as tall as the notch. Their dots sit at the far ends, by the screen
  edges, windows stop under the camera even while the bar autohides, the bar
  can't be dragged off the top, and a zone's second row is walked from the
  keyboard as a grid. Each MacBook panel's notch width comes from
  macOS readings, kept in `notch-panels.json`, with the housing's corner
  radii: the camera keeps its real shape with the zones in, whatever the
  bar's rounding, and only that shape reveals the bar.
  - With autohide, pointing at the camera makes each zone spring out of it
    sideways, and an activity peek springs only the widget that changed out
    of the camera, on its own black badge beside it.
  - A group's drawer slides down out of the bar like a zone out of the
    camera: black, attached, its top corners curving into the bar and its
    bottom corners the camera's.
  - On-demand widgets expand in the bar (the notch has no drawers). A zone
    that outgrows the screen wraps onto a second row at the edge, one black
    shape with the first.
  - On the Bar page, Style, Shape and Surface give way to the Notch tile,
    and Readable over windows is hidden (the notch is always opaque).
  - Other screens show the same two black zones.
- **Activity peeks show just the widget**: with autohide, a widget that
  changes no longer brings out its whole zone or the whole bar. It comes out
  alone, on a badge in the bar's shape (its rounding, surface, border and
  shadow), at its own place along the bar, with the bar's timing; the bar
  stays hidden.
- **Preferences stays in its corner on the notch**: when a zone wraps onto a
  second row, the Preferences button keeps its place at the screen edge and
  only the widgets before it wrap.
- **Notch offered wherever the bar sits**: Preferences > Layout offered the
  Notch mode only while the bar was at the top; it now does from any edge,
  since the mode moves the bar there.
- **Shadow on the notch**: the Shadow tile stays on the Bar page in the
  Notch mode; the camera, the zones and their second rows cast it.
- **Drawers are one size on every bar**: a group's strip or menu is always
  the large bar's size, with the bar's spacing, whether the bar is small,
  large or as tall as the notch (on the notch it was the camera's height).
- **Glassy bar background**: Omarchy's bar now steps its background from
  clear to glassy to opaque (a double click on the bar, the menu's
  Transparency, `omarchy bar background`). Powerbar follows: glassy draws the
  bar see-through (35% at most) and blurred, a double click cycles the three,
  and the menu's Transparency works again (it answered "no bar"). Blur needs
  the layer rules in README, "Backdrop blur". On an Omarchy without glassy,
  Powerbar keeps toggling `transparent` as before.
- **Toasts keep their distance from the bar again**: Omarchy's notifications
  now ask the bar its size per screen, and Powerbar answered with a
  vertical bar's size.
- **Omarchy's panel shortcuts recognised again**: Omarchy now binds Super+Ctrl+A
  and the other panel keys in a new form, so Preferences showed Audio,
  Bluetooth and the rest without their shortcut. Both forms are read.
- **Moving a widget no longer rebuilds the bar** (Qt 6.12): every move,
  on the bar or in Preferences, emptied the bar for a moment and built every
  widget again, so the icons blinked out and the bar seemed to reload. Qt
  6.12 handed Powerbar's own edited config over in a form whose lists
  Omarchy's layout reader does not accept; the bar takes a plain copy now.
- **Battery percentage shown whole**: Omarchy's Power widget now draws its
  percentage as a label beside the battery icon, and Powerbar sized the
  widget to the icon alone, so "100%" was cut off. The label counts now.
- **Shortcuts bound on first start**: a new install binds Super+B to the
  keyboard mode and Super+Ctrl+/ to its search, each only where nothing else
  holds the keys, and a notification says what it bound and what holds any
  key it left alone. An existing setup is not touched; README has the two
  commands to bind them by hand.
- **Arrow keys in one keycap**: the key legend and the `?` sheet draw the
  arrows as one keycap (←→↓) and their vim letters as another (hjkl),
  as Atlas does, instead of a cap per key.
- **Widgets stay in their groups when Omarchy edits them**: cycling the
  clock's format, or pinning a tray icon, made Omarchy save the widget
  without Powerbar's keys; it got a new id, left its group and the group
  lost it for good (the tray also lost its On demand setting). The bar now
  puts those keys back from the layout it showed before.
- **Which code is running**: `omarchy-shell powerbar build` answers the
  version, a digest of the files the bar loaded, its git commit and when it
  loaded. `tools/build-check.sh` compares it with the checkout and says
  `current` or `stale`, so a restart that kept older code (or none at all)
  is caught after an update.
- **Omarchy contract check**: `tools/omarchy-contract.cjs` (also part of
  `tools/validate.sh`) checks the installed Omarchy still has every line,
  theme token and UI type Powerbar relies on, about 200 checks, and names
  the Omarchy file and the missing text when one drifts after an update.
- **Search shortcut**: `omarchy-shell powerbar keysSearch` starts the
  keyboard mode with its `/` search already open, for jumping straight to a
  widget by name. Bind it in Preferences → Bar → Keyboard ("Bar search",
  suggested Super+Ctrl+/) or with `set shortcut.bar:search`.
- **Ready for Qt 6.12**: the palette is read as `Commons.Color`, as Omarchy
  now does, since Qt 6.12's QtQuick brings its own `Color` type that would
  shadow it. `tools/validate.sh` fails on a bare `Color.` reference.

## 0.7.0 — 2026-10-11

A highlight that slides from widget to widget, a fuller keyboard mode with
vim and page keys and a two-column shortcut sheet, and a frame log for
debugging.

- **Sliding highlight**: the hover highlight and the keyboard
  cursor slide from widget to widget within a zone and along a drawer's
  rows, instead of fading out and in.
- **Keyboard mode**: `^` and `$` jump to the ends as Home and End do, Page
  Up and Page Down jump zone to zone, and Home, End, `^`, `$` work in drawers.
- **Shortcut sheet**: `?` lays out in two columns, every keyboard-mode key
  on the left (all arrows and their vim letters in one "Movement" row) and
  the widgets' and groups' own shortcuts on the right.
- **Key strip**: at bar level the arrows share one "Move" and Tab and
  Shift+Tab one "Zones".
- **Keyboard mode**: `,` opens Preferences, and `,` in Preferences closes
  them and brings the keyboard mode back with the cursor where it was. The
  key strip and the `?` sheet list it.
- **Frame log** for debugging: `"powerbarFrameLog": true` on the bar in
  shell.json (no Preferences switch) writes a timeline of what the bar does
  (`PB-EV` lines: keys, cards, hover, expansions, drawers, slides, drags,
  config) and the frame timing of each motion (`PB-FT` lines, long frames
  flagged) to the shell log. Off by default; nothing runs while off.

## 0.6.0 — 2026-10-10

Faster, steadier expansion and collapse, a keyboard mode that follows the
pointer, and tooltips that move instead of flickering.

- **Expansion and collapse**: from the keyboard, inline dots expand at once
  and the cursor lands on the zone's first widget as it opens (the first
  growth came about 290 ms after the key before); the give-way pause runs
  only when a widget actually has to yield. Zone drawers open after the
  pointer rests 90 ms, as group icons do, so a pointer crossing the bar no
  longer flashes them open.
- **Keyboard mode**: the cursor is the item's own highlight with a crisp
  one-device-pixel ring and moves without a fade; it follows the pointer
  onto the bar and into drawers, and the keys carry on from there. A click
  anywhere else ends the mode, on any monitor. In drawer mode a zone's strip
  previews as the cursor reaches the zone and is walked with the keys along
  the bar.
- **Tooltips and the name card** move to the next widget in place: no
  ghost fading out beside the new one, no card doubled, cut in half or
  flashing in another zone, and a card at either end of the screen stays
  on it.
- **Drag and drop**: a drop into a group drawer no longer runs a correction
  glide over a distance that was never real, and a widget removed mid-drag
  discards its drop.
- **Lighter startup and idle**: the drag label is built on first use,
  widget glyphs are read once per widget, and an autohide slide no longer
  re-places every highlight on each frame.
- A strip's end cells draw their highlight whole.

## 0.5.0 — 2026-10-10

The first release. Powerbar was cloned from Omarchy's built-in bar
(`omarchy.bar`, Omarchy 4 Quattro's shell) on 2026-09-21 and still starts
out looking and behaving exactly like it, answering to the same `omarchy bar`
commands. What it adds:

- **Where each widget lives**: On the bar, On demand or Hidden. On demand
  widgets show for a moment when they change, and otherwise wait in a drawer
  beside the bar or behind their zone's dots. A zone that runs out of room
  folds its widgets behind the same dots instead of overlapping the next.
- **Groups**: widgets gathered under one icon or name that opens them as a
  drawer or menu, with a badge adding up their members' counts.
- **Bar styles**: Flat, Floating or Islands; **autohide**, with activity
  peeks and Omarchy's bar toggle sliding the bar out while held.
- **Appearance scopes**: Shape, Surface and Shadow follow the theme, your
  values everywhere, or your values for one theme; a theme can ship
  `powerbar.toml`.
- **Keyboard mode** for the whole bar, its drawers and groups, with fuzzy
  search; a shortcut for any widget or group, written as a marked block in
  `~/.config/hypr/bindings.lua`.
- **Drag and drop** along the bar, between zones, into drawers and groups.
- **Preferences** (Layout, Groups, Bar), all usable from the keyboard, with an
  icon picker for groups.
- **`omarchy-shell powerbar`**: every setting, widget, group and shortcut from
  the command line, plus an agent skill (`agents/skills/powerbar/`).

Configs from pre-release builds carry over: the flat appearance keys move
into `powerbarAppearance` as the current theme's values, `powerbarIslands:
true` still reads as the Islands style, and the first shortcut write Hyprland accepts
replaces an old `~/.config/hypr/powerbar.lua` (and its loader in `hyprland.lua`)
with the block in `bindings.lua`.
