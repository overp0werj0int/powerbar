// A theme that arranges the bar: its widgets show as it placed them, and
// nothing of the user's own layout or groups is lost (ThemeLayoutModel.js).
const { test } = require('node:test');
const assert = require('node:assert/strict');
const load = require('./load.cjs');
const T = load('ThemeLayoutModel.js');
const H = load('HealModel.js');

const copy = v => JSON.parse(JSON.stringify(v));
const sections = lists => ({ left: [], centerBegin: [], center: [], centerEnd: [], right: [], tray: [], ...lists });
const groups = [{ id: 'g1', label: 'Sound', section: 'right', before: 'pw-a', items: ['pw-a', 'pw-b'] }];
const own = () => ({ id: 'p0werj0int.powerbar', powerbarVisibilityDefault: 'shown', powerbarGroups: copy(groups),
  layout: sections({ left: [{ id: 'omarchy.menu', powerbarInstance: 'pw-m', powerbarVisibility: 'hidden' }],
    right: [{ id: 'omarchy.audio', powerbarInstance: 'pw-a', powerbarVisibility: 'managed' }, { id: 'x.reel', powerbarInstance: 'pw-b' }] }) });
// What Omarchy hands over: the theme's layout with the user's settings on it.
const themed = () => ({ ...own(), layout: sections({
  left: [{ id: 'omarchy.menu', powerbarInstance: 'pw-m', powerbarVisibility: 'hidden', label: 'Start' }, { id: 'omarchy.window-list' }],
  right: [{ id: 'omarchy.audio', powerbarInstance: 'pw-a', powerbarVisibility: 'managed' }, { id: 'omarchy.clock', format: 'h:mm AP' }] }) });
const read = (bar, owner = 'omarchy-95') => { const memo = T.read(bar, owner, false); return { bar, memo }; };

// The disk under a theme that lists widgets, under one that doesn't, and a
// user's own shell.json.
const placed = JSON.stringify({ bar: { layout: { left: ['omarchy.menu', 'omarchy.window-list'], right: [{ id: 'omarchy.audio' }, { id: 'omarchy.clock' }] }, id: null } });
const disk = (name, theme, edits = '', mine = own()) => T.onDisk(name, theme, edits, JSON.stringify({ version: 1, bar: mine }));
const on95 = (edits, mine) => disk('omarchy-95', placed, edits, mine);
const fresh = { owner: '', widgets: '' };
const after = (owner, bar) => ({ owner, widgets: T.widgetsOf(bar.layout) });

test('what a theme does to the bar is read from its unpacked shell.json', () => {
  const does = text => { const d = T.onDisk('t', text, '', ''); return [d.layout, d.dock]; };
  assert.deepEqual(does('{"bar":{"layout":{"left":[]},"id":null},"dock":{"position":"bar"}}'), [true, false]);
  assert.deepEqual(does('{"bar":{"widgets":[]},"dock":{"position":"bar"}}'), [false, true]);
  for (const text of ['', 'not json', 'null', '{"bar":null}', '[]', undefined]) assert.deepEqual(does(text), [false, false], text);
});

test('a layout is the theme\'s when it holds the theme\'s widgets, or an edit of them', () => {
  assert.equal(T.ownerOf(themed().layout, on95(), fresh), 'omarchy-95');
  const edit = sections({ right: [{ id: 'x.only' }] });
  assert.equal(T.ownerOf(edit, on95(JSON.stringify({ 'omarchy-95': { bar: { layout: edit } } })), fresh), 'omarchy-95', 'as the edits file has it');
  const byPowerbar = read(themed()).bar; byPowerbar.layout.left.pop();
  assert.equal(T.ownerOf(byPowerbar.layout, on95(), fresh), 'omarchy-95', 'by its instances');
  assert.equal(T.ownerOf(edit, on95(), after('omarchy-95', themed())), 'omarchy-95', 'changed by a command, the file not written yet');
});

test('the user\'s own layout is theirs whatever theme the disk names', () => {
  assert.equal(T.ownerOf(own().layout, disk('nord', ''), fresh), '');
  assert.equal(T.ownerOf(own().layout, on95(), fresh), '', 'omarchy update sets the theme aside');
  const edited = own(); edited.layout.left.push({ id: 'x.new' });
  assert.equal(T.ownerOf(edited.layout, on95(), after('', edited)), '', 'just written by Powerbar, the file not yet');
});

test('a theme\'s layout stays its own until the shell has read the next theme\'s files', () => {
  assert.equal(T.ownerOf(themed().layout, disk('nord', ''), after('omarchy-95', themed())), 'omarchy-95');
  assert.equal(T.ownerOf(own().layout, disk('nord', ''), after('omarchy-95', themed())), '');
  const same = themed();
  assert.equal(T.ownerOf(same.layout, disk('nord', '', '', same), after('omarchy-95', same)), '', 'the user\'s own has the same widgets');
});

test('the theme\'s widgets show as placed, whatever the user hid or folded', () => {
  const { bar } = read(themed());
  const entries = [...bar.layout.left, ...bar.layout.right];
  assert.ok(entries.every(e => !('powerbarVisibility' in e)));
  assert.equal(bar.layout.left[0].label, 'Start');
  assert.equal(bar.layout.right[1].format, 'h:mm AP');
  assert.deepEqual(entries.map(e => e.powerbarInstance), ['theme-omarchy-95-omarchy.menu', 'theme-omarchy-95-omarchy.window-list',
    'theme-omarchy-95-omarchy.audio', 'theme-omarchy-95-omarchy.clock']);
});

test('two of one widget get two instances', () => {
  const bar = themed(); bar.layout.right.push({ id: 'omarchy.clock' });
  const ids = read(bar).bar.layout.right.map(e => e.powerbarInstance);
  assert.equal(new Set(ids).size, ids.length);
});

test('the user\'s groups are set aside, never pruned, and come back with a write', () => {
  const { bar, memo } = read(themed());
  assert.deepEqual(bar.powerbarGroups, []);
  assert.equal(H.heal(bar, { theme: 'omarchy-95', thirdParty: () => false, newInstance: () => 'pw-new' }), null);
  bar.powerbarStyle = 'islands';
  T.write(bar, memo);
  assert.deepEqual(bar.powerbarGroups, groups);
});

test('the heal without the read would prune them', () => {
  const plan = H.heal({ ...themed(), layout: sections({ right: [{ id: 'omarchy.clock', powerbarInstance: 'pw-c' }] }) }, { thirdParty: () => false, newInstance: () => 'n' });
  assert.deepEqual(plan.members, ['pw-a', 'pw-b']);
});

test('a write that leaves the layout alone leaves the theme\'s own', () => {
  const { bar, memo } = read(themed());
  T.write(bar, memo);
  assert.deepEqual(bar, themed());
});

test('an edit to the theme\'s layout is kept and read back as it is', () => {
  const { bar, memo } = read(themed());
  bar.layout.right[0].powerbarVisibility = 'managed';
  bar.layout.left.push({ id: 'x.new', powerbarInstance: 'pw-n' });
  bar.powerbarGroups.push({ id: 'g95', section: 'right', items: ['pw-n'] });
  T.write(bar, memo);
  assert.deepEqual(bar.powerbarGroups.map(g => [g.id, g.theme]), [['g1', undefined], ['g95', 'omarchy-95']]);
  const again = read(copy(bar)).bar;
  assert.deepEqual(again.layout, bar.layout);
  assert.deepEqual(again.powerbarGroups.map(g => g.id), ['g95']);
});

test('reading twice changes nothing', () => {
  const once = read(themed()).bar;
  assert.deepEqual(read(copy(once)).bar, once);
});

test('the user\'s own layout is untouched, and a theme\'s groups stay out of it', () => {
  const plain = own(), before = copy(plain);
  T.write(plain, T.read(plain, '', false));
  assert.deepEqual(plain, before);
  const mixed = own(); mixed.powerbarGroups.unshift({ id: 'g95', theme: 'omarchy-95', items: ['theme-omarchy-95-omarchy.audio'] });
  const full = copy(mixed), memo = T.read(mixed, '', false);
  assert.deepEqual(mixed.powerbarGroups, groups);
  assert.equal(H.heal(mixed, { thirdParty: () => false, newInstance: () => 'n' }), null);
  T.write(mixed, memo);
  assert.deepEqual(mixed, full);
});

test('a config without groups gets no groups key', () => {
  const bar = themed(); delete bar.powerbarGroups;
  T.write(bar, T.read(bar, 'omarchy-95', false));
  assert.ok(!('powerbarGroups' in bar));
});

test('under a dock in the bar the center\'s groups show on the right and are saved where they were', () => {
  const bar = own();
  bar.powerbarGroups = [{ id: 'c', section: 'centerBegin', before: 'pw-a', items: ['pw-a'] }, { id: 'd', section: 'left', items: ['pw-m'] }];
  const saved = copy(bar.powerbarGroups);
  const memo = T.read(bar, '', true);
  assert.deepEqual(bar.powerbarGroups.map(g => g.section), ['right', 'left']);
  T.write(bar, memo);
  assert.deepEqual(bar.powerbarGroups, saved);
  const moved = copy(bar), again = T.read(moved, '', true);
  moved.powerbarGroups[0].section = 'left';
  T.write(moved, again);
  assert.equal(moved.powerbarGroups[0].section, 'left');
});

test('the visibility marker of an old config waits for the user\'s own layout', () => {
  const old = themed(); delete old.powerbarVisibilityDefault;
  const plan = H.heal(read(old).bar, { ownLayout: false, thirdParty: () => true, newInstance: () => 'n' });
  assert.ok(!plan || !plan.marker);
});
