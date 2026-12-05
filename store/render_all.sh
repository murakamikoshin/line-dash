#!/bin/bash
# Renders every language's screenshots for iPhone 6.9" and iPad 13". Usage: store/render_all.sh
cd "$(dirname "$0")"
ls copy/*.json | sed 's#copy/##; s#\.json##' > /tmp/ld_langs.txt
cat /tmp/ld_langs.txt | xargs -P 3 -I{} sh -c 'node compose.mjs {} iphone >/dev/null 2>&1 && node compose.mjs {} ipad >/dev/null 2>&1 && echo done {} || echo FAIL {}'
