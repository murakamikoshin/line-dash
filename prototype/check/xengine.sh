#!/bin/bash
# Same bots, same seeds, two JS engines (V8 via node, JavaScriptCore via jsc). Must print IDENTICAL.
set -e
here=$(cd "$(dirname "$0")" && pwd); tmp=$(mktemp -d)
JSC=/System/Library/Frameworks/JavaScriptCore.framework/Versions/Current/Helpers/jsc
python3 "$here/bundle.py" "$here/trace_tail.js" "$tmp" "var NRUN=${1:-1};"
node "$tmp/node.js" > "$tmp/v8.txt" & "$JSC" "$tmp/jsc.js" > "$tmp/jsc.txt" & wait
if diff "$tmp/v8.txt" "$tmp/jsc.txt" > "$tmp/diff.txt"; then echo "IDENTICAL ($(wc -l < "$tmp/v8.txt") runs)"; grep -E '^rival' "$tmp/v8.txt"; cp "$tmp/v8.txt" "${2:-/dev/null}"; else echo "DIFFERENT"; head -20 "$tmp/diff.txt"; exit 1; fi
