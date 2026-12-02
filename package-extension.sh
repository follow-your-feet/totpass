#!/bin/bash
# Builds the store upload packages: build/totpass-firefox.zip and build/totpass-chrome.zip.
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p build
for browser in firefox chrome; do
    dir=$(mktemp -d)
    cp -R extension/. "$dir/"
    # "key" only pins the extension ID of the unpacked development copy; the stores assign their own.
    # Each store also gets only the manifest entries its browser understands.
    python3 - "$dir/manifest.json" "$browser" <<'PY'
import json, sys
path, browser = sys.argv[1:]
m = json.load(open(path))
m.pop("key", None)
if browser == "chrome":
    m.pop("browser_specific_settings", None)
    m["background"].pop("scripts", None)
else:
    m["background"].pop("service_worker", None)
json.dump(m, open(path, "w"), indent=2, ensure_ascii=False)
PY
    rm -f "build/totpass-$browser.zip"
    (cd "$dir" && zip -q -r -X "$OLDPWD/build/totpass-$browser.zip" . -x ".*")
    rm -rf "$dir"
    echo "build/totpass-$browser.zip"
done
