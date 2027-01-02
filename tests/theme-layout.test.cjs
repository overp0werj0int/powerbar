// A theme that arranges the bar: its widgets show as it placed them, and
// nothing of the user's own layout or groups is lost (ThemeLayoutModel.js).
const { test } = require('node:test');
const assert = require('node:assert/strict');
const load = require('./load.cjs');
const T = load('ThemeLayoutModel.js');
const H = load('HealModel.js');

const copy = v => JSON.parse(JSON.stringify(v));
const does = { layout: true, dock: false };
const none = { layout: false, dock: false };
const sections = lists => ({ left: [], centerBegin: [], center: [], centerEnd: [], right: [], tray: [], ...lists });
const groups = [{ id: 'g1', label: 'Sound', section: 'right', before: 'pw-a', items: ['pw-a', 'pw-b'] }];
const own = () => ({ id: 'p0werj0int.powerbar', powerbarVisibilityDefault: 'shown', powerbarGroups: copy(groups),
  layout: sections({ left: [{ id: 'omarchy.menu', powerbarInstance: 'pw-m', powerbarVisibility: 'hidden' }],
    right: [{ id: 'omarchy.audio', powerbarInstance: 'pw-a', powerbarVisibility: 'managed' }, { id: 'x.reel', powerbarInstance: 'pw-b' }] }) });
// What Omarchy hands over: the theme's layout with the user's settings on it.
const themed = () => ({ ...own(), layout: sections({
  left: [{ id: 'omarchy.menu', powerbarInstance: 'pw-m', powerbarVisibility: 'hidden', label: 'Start' }, { id: 'omarchy.window-list' }],
  right: [{ id: 'omarchy.audio', powerbarInstance: 'pw-a', powerbarVisibility: 'managed' }, { id: 'omarchy.clock', format: 'h:mm AP' }] }) });
const read = (bar, name = 'omarchy-95', effect = does) => { const memo = T.read(bar, name, effect); return { bar, memo }; };

test('the effect of a theme is read from its unpacked shell.json', () => {
  assert.deepEqual(T.effect('{"bar":{"layout":{"left":[]},"id":null},"dock":{"position":"bar"}}'), { layout: true, dock: false });
  assert.deepEqual(T.effect('{"bar":{"widgets":[]},"dock":{"position":"bar"}}'), { layout: false, dock: true });
  for (const text of ['', 'not json', 'null', '{"bar":null}', '[]']) assert.deepEqual(T.effect(text), none, text);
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
  T.write(plain, T.read(plain, 'nord', none));
  assert.deepEqual(plain, before);
  const mixed = own(); mixed.powerbarGroups.unshift({ id: 'g95', theme: 'omarchy-95', items: ['theme-omarchy-95-omarchy.audio'] });
  const full = copy(mixed), memo = T.read(mixed, 'nord', none);
  assert.deepEqual(mixed.powerbarGroups, groups);
  assert.equal(H.heal(mixed, { thirdParty: () => false, newInstance: () => 'n' }), null);
  T.write(mixed, memo);
  assert.deepEqual(mixed, full);
});

test('a config without groups gets no groups key', () => {
  const bar = themed(); delete bar.powerbarGroups;
  T.write(bar, T.read(bar, 'omarchy-95', does));
  assert.ok(!('powerbarGroups' in bar));
});

test('under a dock in the bar the center\'s groups show on the right and are saved where they were', () => {
  const bar = own();
  bar.powerbarGroups = [{ id: 'c', section: 'centerBegin', before: 'pw-a', items: ['pw-a'] }, { id: 'd', section: 'left', items: ['pw-m'] }];
  const saved = copy(bar.powerbarGroups), dock = { layout: false, dock: true };
  const memo = T.read(bar, 'bound', dock);
  assert.deepEqual(bar.powerbarGroups.map(g => g.section), ['right', 'left']);
  T.write(bar, memo);
  assert.deepEqual(bar.powerbarGroups, saved);
  const moved = copy(bar), again = T.read(moved, 'bound', dock);
  moved.powerbarGroups[0].section = 'left';
  T.write(moved, again);
  assert.equal(moved.powerbarGroups[0].section, 'left');
});
