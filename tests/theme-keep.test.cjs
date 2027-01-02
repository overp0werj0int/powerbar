// ThemeKeep.sh in a temporary HOME with a stub omarchy-bar: Powerbar is kept
// under a theme that arranges the bar, unless the user chose another there.
const { test } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');

const ID = 'p0werj0int.powerbar';
const script = path.join(__dirname, '..', 'ThemeKeep.sh');
const hasJq = spawnSync('jq', ['--version']).status === 0;

// What `omarchy-bar` was asked, for a theme's unpacked file, the user's bar id
// and the edits saved by theme.
function run({ theme = { bar: { layout: {}, id: null } }, bar = { id: ID }, edits, name = 'omarchy-95' }) {
  const home = fs.mkdtempSync(path.join(os.tmpdir(), 'powerbar-keep-'));
  const put = (file, value) => {
    fs.mkdirSync(path.dirname(path.join(home, file)), { recursive: true });
    fs.writeFileSync(path.join(home, file), typeof value === 'string' ? value : JSON.stringify(value));
  };
  const state = '.local/state/omarchy/';
  if (name) put(state + 'current/theme.name', name + '\n');
  if (theme) put(state + 'current/theme/unpacked/shell.json', theme);
  if (edits !== undefined) put(state + 'theme-layout-edits.json', edits);
  put('.config/omarchy/shell.json', { version: 1, bar });
  put('bin/omarchy-bar', '#!/bin/sh\necho "$*" >> "$HOME/asked"\n');
  fs.chmodSync(path.join(home, 'bin/omarchy-bar'), 0o755);
  const done = spawnSync('bash', [script, ID], { encoding: 'utf8', env: { ...process.env, HOME: home, PATH: `${home}/bin:${process.env.PATH}` } });
  const asked = fs.existsSync(path.join(home, 'asked')) ? fs.readFileSync(path.join(home, 'asked'), 'utf8').trim() : '';
  fs.rmSync(home, { recursive: true });
  return { asked, status: done.status };
}

test('a theme that takes the bar away is asked for Powerbar once', { skip: !hasJq }, () => {
  assert.equal(run({}).asked, `use ${ID}`);
  assert.equal(run({ edits: {} }).asked, `use ${ID}`);
  assert.equal(run({ edits: { bound: { bar: { id: null } }, 'omarchy-95': { bar: { position: 'top' } } } }).asked, `use ${ID}`);
});
test('a bar saved for the theme stands, Omarchy\'s own included', { skip: !hasJq }, () => {
  assert.equal(run({ edits: { 'omarchy-95': { bar: { id: null } } } }).asked, '');
  assert.equal(run({ edits: { 'omarchy-95': { bar: { id: ID } } } }).asked, '');
});
test('nothing is asked when Powerbar is not the user\'s bar or the theme leaves the bar be', { skip: !hasJq }, () => {
  assert.equal(run({ bar: {} }).asked, '');
  assert.equal(run({ bar: { id: 'other.bar' } }).asked, '');
  assert.equal(run({ theme: { bar: { widgets: [] } } }).asked, '');
  assert.equal(run({ theme: null }).asked, '');
  assert.equal(run({ name: '' }).asked, '');
  assert.deepEqual(run({ edits: 'not json' }), { asked: '', status: 0 });
});
