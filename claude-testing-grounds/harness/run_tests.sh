#!/usr/bin/env bash
# Language-support test suite. Usage: claude-testing-grounds/harness/run_tests.sh [file ...]
# For every test file it checks: filetype, treesitter highlighting, expected LSP clients attach and
# answer requests, format-on-save works (or is correctly absent), and :messages has no errors.
# Runs on a temporary copy, so the test files themselves are never modified.
set -u
export HARNESS_DIR="$(cd "$(dirname "$0")" && pwd)"
SRC="$(dirname "$HARNESS_DIR")"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
cp -r "$SRC/." "$T/"; rm -rf "$T/harness"
FILES="${*:-test.py test.c test.cpp Test.java test.kt gotest/main.go test.ts test.tsx test.js test.jsx test.html test.css test.json test.xml test.yaml test.sh test.lua test.toml test.ini test.conf tmux.conf .env}"
printf '%s\n' $FILES | xargs -P 22 -I{} sh -c "cd \"$T/\$(dirname {})\" && timeout 300 nvim -n --headless \"\$(basename {})\" -c 'luafile $HARNESS_DIR/lang_test.lua' 2>&1 | grep -vE '^\s*\$'" | tee "$T/out.txt"
echo "== $(grep -c '^OK' "$T/out.txt")/$(printf '%s\n' $FILES | wc -l) passed"
grep -q '^FAIL' "$T/out.txt" && exit 1 || exit 0
