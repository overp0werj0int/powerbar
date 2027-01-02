.import "SectionsModel.js" as SectionsModel

// A theme can arrange the bar itself (its theme.toml's [bar] lists, which
// Omarchy lays over shell.json as the whole `layout`), or put the dock in the
// bar's middle. The bar's other keys, powerbarGroups among them, stay the
// user's. So every config from the host is read here before it shows, and
// every write reads it first and writes it back after (ConfigStore):
//
//   - The theme's widgets show as the theme placed them. Omarchy carries the
//     user's settings for a widget over to the theme's entry, Powerbar's keys
//     among them, which would hide or fold what the theme shows. They go, and
//     each entry gets an instance named for the theme.
//   - A group belongs to the layout it was made in: one made on a theme's bar
//     carries `theme`, and only the groups of the layout on screen are read.
//     The others are set aside and come back with the write, since their
//     members are not in this layout and would be pruned as uninstalled.
//   - Under a dock in the bar's middle Omarchy shows the center's widgets on
//     the right, for as long as it is there; the center's groups go along.
//
// An edit made on the theme's layout is Omarchy's to keep, for that theme
// alone. Once Powerbar saved one, its entries hold what the user chose there
// and are read as they are.

function isObject(value) { return !!value && typeof value === "object" && !Array.isArray(value) }
function list(value) { return Array.isArray(value) ? value : [] }
function copy(value) { return value === undefined ? undefined : JSON.parse(JSON.stringify(value)) }
function same(a, b) { return JSON.stringify(a) === JSON.stringify(b) }

function parsed(text) {
  try { var value = JSON.parse(String(text || "")); return isObject(value) ? value : {} } catch (e) { return {} }
}
function barOf(config) { return isObject(config) && isObject(config.bar) ? config.bar : {} }

// What the disk says: the current theme's name, its unpacked shell.json, the
// user's edits to themes and the user's own shell.json (texts).
//   layout  the theme lists the bar's widgets
//   dock    it puts the dock in the bar
//   placed  the widgets it lists, and those of the user's edit to it (widgetsOf)
//   own     the user's own widgets
function onDisk(name, theme, edits, own) {
  var config = parsed(theme), layout = barOf(config).layout
  var edit = barOf(parsed(edits)[name]).layout
  return {
    name: String(name || ""),
    layout: isObject(layout),
    dock: !isObject(layout) && isObject(config.dock) && config.dock.position === "bar",
    placed: [layout, edit].filter(isObject).map(widgetsOf),
    own: widgetsOf(barOf(parsed(own)).layout)
  }
}
// The widgets of a layout, wherever they stand, as one string.
function widgetsOf(layout) { return entries(layout).map(SectionsModel.idOf).sort().join(" ") }

// Whose layout a config holds: a theme's name, or "" for the user's own. The
// disk alone can't say. Omarchy reads the theme's files one by one after a
// switch, and shows the user's own layout under any theme while `omarchy
// update` migrates it, so the layout is known by what is in it. `disk` is
// onDisk()'s; `last` the { owner, widgets } this answered before.
function ownerOf(layout, disk, last) {
  var widgets = widgetsOf(layout), theme = disk.layout ? disk.name : ""
  if (theme && (edited(layout, theme) || disk.placed.indexOf(widgets) >= 0)) return theme
  if (last.owner && edited(layout, last.owner)) return last.owner
  if (widgets === disk.own) return ""
  return widgets === last.widgets ? last.owner : theme
}

function prefix(theme) { return "theme-" + theme + "-" }
function entries(layout) {
  return SectionsModel.sections.reduce(function(all, name) { return all.concat(list(layout && layout[name])) }, [])
}
function edited(layout, theme) {
  return entries(layout).some(function(entry) {
    return isObject(entry) && String(entry.powerbarInstance || "").indexOf(prefix(theme)) === 0
  })
}
function asPlaced(layout, theme) {
  var count = {}
  SectionsModel.sections.forEach(function(name) {
    if (!Array.isArray(layout[name])) return
    layout[name] = layout[name].map(function(entry) {
      var shown = {}, id = SectionsModel.idOf(entry)
      if (isObject(entry)) for (var key in entry) if (key.indexOf("powerbar") !== 0) shown[key] = entry[key]
      shown.id = id
      count[id] = (count[id] || 0) + 1
      shown.powerbarInstance = prefix(theme) + id + (count[id] > 1 ? "-" + count[id] : "")
      return shown
    })
  })
}

// Reads a bar config in place. `owner`: whose layout it is (ownerOf), `dock`:
// the theme puts the dock in the bar. Returns what write() needs. Reading a
// read config changes nothing.
function read(bar, owner, dock) {
  var memo = { owner: owner || "", aside: [], moved: {}, layout: null, read: null }
  if (!isObject(bar)) return memo
  if (memo.owner && isObject(bar.layout) && !edited(bar.layout, owner)) {
    memo.layout = copy(bar.layout)
    asPlaced(bar.layout, owner)
    memo.read = copy(bar.layout)
  }
  if (!Array.isArray(bar.powerbarGroups)) return memo
  var here = []
  bar.powerbarGroups.forEach(function(group, index) {
    if (isObject(group) && String(group.theme || "") !== memo.owner) memo.aside.push({ index: index, group: group })
    else here.push(group)
  })
  if (memo.aside.length) bar.powerbarGroups = here
  var centerEmpty = SectionsModel.centerLists.every(function(name) { return !list(bar.layout && bar.layout[name]).length })
  if (dock && centerEmpty) here.forEach(function(group) {
    if (!isObject(group) || SectionsModel.centerLists.indexOf(group.section) < 0) return
    memo.moved[group.id] = { section: group.section, before: group.before }
    group.section = "right"
    group.before = ""
  })
  return memo
}

// Undoes read() on a config an edit has since changed: what it changed stays.
function write(bar, memo) {
  if (!isObject(bar) || !memo) return
  if (memo.layout && same(bar.layout, memo.read)) bar.layout = memo.layout
  var groups = list(bar.powerbarGroups).slice()
  groups.forEach(function(group) {
    if (!isObject(group)) return
    if (memo.owner) group.theme = memo.owner
    var was = memo.moved[group.id]
    if (!was || group.section !== "right" || group.before) return
    group.section = was.section
    if (was.before === undefined) delete group.before
    else group.before = was.before
  })
  memo.aside.forEach(function(entry) { groups.splice(Math.min(entry.index, groups.length), 0, entry.group) })
  if (Array.isArray(bar.powerbarGroups) || groups.length) bar.powerbarGroups = groups
}
