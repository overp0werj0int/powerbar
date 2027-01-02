import QtQuick
import QtTest
import "../../BarKeysModel.js" as BarKeysModel
import "../../BarModel.js" as BarModel
import "../../CliModel.js" as CliModel
import "../../GroupsModel.js" as GroupsModel
import "../../HealModel.js" as HealModel
import "../../ManagedModel.js" as ManagedModel
import "../../PreferencesModel.js" as PreferencesModel
import "../../RenderModel.js" as RenderModel
import "../../ThemeLayoutModel.js" as ThemeLayoutModel
import "../../TrayItemsModel.js" as TrayItemsModel
import "../../ZoneFitModel.js" as ZoneFitModel

// Every model that imports another, loaded by Qt's engine: each answer here
// comes through the import. tests/model-imports.test.cjs keeps the list whole.
TestCase {
  name: "ModelImportsInQml"
  function layout() {
    return { left: [], centerBegin: [], center: [], centerEnd: [{ id: "a", powerbarInstance: "pa" }], right: [],
      tray: [{ id: "t", powerbarInstance: "pt" }] }
  }
  function test_zoneLists() {
    compare(CliModel.widgetPatch({ zone: "x" }, {}).error, "zone is one of left, centerBegin, center, centerEnd, right")
    compare(GroupsModel.groups({ layout: layout(), powerbarGroups: [{ id: "g", section: "centerBegin", items: [] }] })[0].section, "centerBegin")
    var config = { bar: { layout: layout() } }
    verify(BarModel.moveInstanceInConfig(config, "tray", "pt", "centerEnd", "pa"))
    compare(config.bar.layout.centerEnd[0].id, "t")
    compare(Object.keys(RenderModel.split([])).join(), "left,centerBegin,center,centerEnd,right")
    compare(PreferencesModel.zonesOnly().length, 5)
    compare(ManagedModel.layoutEntries({ layout: layout() }).length, 2)
    compare(TrayItemsModel.entries({ centerEnd: [{ type: "trayItem", item: "x" }] }).length, 1)
    compare(HealModel.heal({ layout: layout(), powerbarVisibilityDefault: "shown" }, { previous: layout(), theme: "nord" }), null)
    compare(HealModel.heal({ layout: layout() }, { previous: layout(), thirdParty: function(entry) { return entry.id === "a" } }).entries[0].keys.powerbarVisibility, "managed")
  }
  function test_themeLayout() {
    var bar = { layout: layout() }
    ThemeLayoutModel.read(bar, "t", { layout: true })
    compare(bar.layout.centerEnd[0].powerbarInstance, "theme-t-a")
  }
  function test_visibilityModes() {
    compare(CliModel.widgetPatch({ visibility: "x" }, {}).error, "visibility is one of shown, managed, hidden")
    compare(PreferencesModel.rows.join(), "shown,managed,hidden,tray")
    compare(PreferencesModel.mode({ id: "a" }, null, true), "managed")
    compare(GroupsModel.groups({ layout: layout(), powerbarGroups: [{ id: "g", visibility: "managed", items: [] }] })[0].visibility, "managed")
    verify(!BarModel.moveInstanceInConfig({ bar: { layout: layout() } }, "tray", "pt", "left", "", "x"))
    compare(TrayItemsModel.moveOut({ bar: { layout: layout() } }, { id: "app" }, "left", "x", "", "k"), null)
  }
  function test_ranges() {
    compare(CliModel.check(CliModel.find("spacing"), 17, {}).error, "spacing is from 0 to 16")
    compare(CliModel.check(CliModel.find("notchWidth"), 601, {}).error, "notchWidth is from 40 to 600")
    compare(CliModel.check(CliModel.find("revealSeconds"), 61, {}).error, "revealSeconds is from 1 to 60")
    compare(CliModel.check(CliModel.find("shape.rounding"), 14, { roundingMax: 13 }).error, "shape.rounding is from 0 to 13")
  }
  function test_choices() {
    compare(CliModel.find("style").choices.join(), "flat,floating,islands,notch")
    compare(CliModel.find("surface.text").choices.join(), "theme,light,dark")
    compare(CliModel.groupPatch({ face: "x" }).error, "face is one of glyph, text, both")
    compare(CliModel.groupPatch({ iconImage: "/a/../b.svg" }).error, "iconImage is an absolute path to an SVG or PNG")
    compare(CliModel.groupName(Array(82).join("x")).error, "label is at most 80 characters")
  }
  function test_fitZones() {
    compare(BarKeysModel.zoneStep(["left", "left", "right"], 0, 1), 2)
    var input = { notch: 0, zones: { left: [{ key: "a" }, { key: "b" }], before: [], anchor: null, after: [], right: [] } }
    compare(ZoneFitModel.stateOf(input, { folded: { left: ["b"], center: [], right: [] }, order: ["b"] }).order.join(), "b")
  }
}
