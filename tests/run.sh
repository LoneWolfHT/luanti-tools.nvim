#!/bin/sh
# Runs the specs, each in a Neovim of its own with its own directories.
#   tests/run.sh [name ...]
# Specs that need Flint, Luanti or lua-language-server find them on PATH or in
# FLINT, LUANTI and LUA_LS, and say which tests they skip without them.
set -eu
LT_ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
real_data=${XDG_DATA_HOME:-$HOME/.local/share}/nvim
find_tool() { command -v "$1" 2>/dev/null || { [ -x "$2" ] && echo "$2"; } || true; }
FLINT=${FLINT:-$(find_tool flint "$real_data/luanti-tools/bin/flint")}
LUANTI=${LUANTI:-$(find_tool luanti "$HOME/Apps/luanti/bin/luanti")}
LUA_LS=${LUA_LS:-$(find_tool lua-language-server "$real_data/mason/bin/lua-language-server")}
export LT_ROOT FLINT LUANTI LUA_LS

[ $# -gt 0 ] || set -- $(cd "$LT_ROOT/tests" && ls ./*_spec.lua | sed 's|^\./||; s|_spec\.lua$||')
for name in "$@"; do
  (
    dir="$work/$name"
    mkdir -p "$dir/files"
    export LT_WORK="$dir/files" XDG_STATE_HOME="$dir/state" XDG_CACHE_HOME="$dir/cache" XDG_DATA_HOME="$dir/data" XDG_CONFIG_HOME="$dir/config"
    if timeout 90 "${NVIM:-nvim}" --headless -u NONE --cmd "set rtp^=$LT_ROOT" --cmd 'filetype plugin indent on' --cmd 'syntax on' \
      -c "luafile $LT_ROOT/plugin/luanti-tools.lua" -c "luafile $LT_ROOT/tests/helper.lua" -c "lua Run('$name')" >"$dir/log" 2>&1; then
      echo ok >"$dir/result"
    fi
  ) &
done
wait
failed=0
for name in "$@"; do
  sed "s/^/$name: /" "$work/$name/log"
  echo
  [ -f "$work/$name/result" ] || failed=1
done
[ $failed = 0 ] || { echo 'tests FAILED'; exit 1; }
echo 'tests OK'
