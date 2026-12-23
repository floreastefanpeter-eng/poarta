#!/usr/bin/env bash
# Everything CI checks, runnable locally: ./tools/check.sh
set -euo pipefail
cd "$(dirname "$0")/.."

mkdir -p build
if [ ! -f globalTypes.d.luau ]; then
	curl -sSfL -o globalTypes.d.luau https://raw.githubusercontent.com/JohnnyMorganz/luau-lsp/1.71.0/scripts/globalTypes.d.luau
fi

echo "== format";   stylua --check src tests tools
echo "== lint";     selene src
echo "== types";    rojo sourcemap default.project.json -o sourcemap.json
luau-lsp analyze --definitions=globalTypes.d.luau --sourcemap=sourcemap.json --base-luaurc=.luaurc --no-strict-dm-types src
echo "== build";    rojo build -o build/Poarta.rbxl
echo "== tests";    lune run tests/run
echo "All good."
