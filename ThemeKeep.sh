#!/usr/bin/env bash
# Keeps Powerbar as the bar under a theme that arranges the bar itself (Bar.qml
# runs it as the bar goes away; tests/theme-keep.test.cjs checks it).
#
#   $1 Powerbar's plugin id
#
# Such a theme takes the user's bar.id away while it is on, and Omarchy shows
# its own bar. `omarchy bar use` is how a user keeps another one there: Omarchy
# saves that as their change to this theme, so it holds each time the theme
# comes back and is asked once. Nothing is done unless all of this is true:
# the theme takes the id, shell.json still names Powerbar, and the user has no
# choice of bar saved for this theme (`omarchy bar reset` there is one).
set -u
id="${1:-}"
state="$HOME/.local/state/omarchy"
edits="$state/theme-layout-edits.json"
[ -n "$id" ] || exit 2
theme=$(cat -- "$state/current/theme.name" 2>/dev/null) && [ -n "$theme" ] || exit 0

jq -e '.bar | type == "object" and has("id") and .id == null' "$state/current/theme/unpacked/shell.json" >/dev/null 2>&1 || exit 0
jq -e --arg id "$id" '.bar.id == $id' "$HOME/.config/omarchy/shell.json" >/dev/null 2>&1 || exit 0
if [ -s "$edits" ]; then
  jq -e --arg theme "$theme" '(.[$theme].bar // {}) | has("id") | not' "$edits" >/dev/null 2>&1 || exit 0
fi
# Omarchy saves it for the theme of the moment: only while that is still this one.
[ "$(cat -- "$state/current/theme.name" 2>/dev/null)" = "$theme" ] || exit 0
exec omarchy-bar use "$id"
