#!/bin/bash
# Fetches the MakeHuman assets build_base_body.py reads (CC0 1.0: the base mesh, the macro
# targets, the head shapes and the default rig), pinned to one commit, into $1 (default
# /tmp/makehuman). Only the data folders, never the AGPL program code.
set -euo pipefail
DEST="${1:-/tmp/makehuman}"
COMMIT=a8bc2d54ff0ac92e78ff71431b1023eda42bf482
if [ ! -d "$DEST/.git" ]; then
	git clone -q --filter=blob:none --no-checkout https://github.com/makehumancommunity/makehuman.git "$DEST"
fi
cd "$DEST"
git sparse-checkout init --no-cone
git sparse-checkout set '/LICENSE.ASSETS.md' '/LICENSE.md' '/makehuman/data/3dobjs/base.obj' \
	'/makehuman/data/rigs/default.mhskel' '/makehuman/data/rigs/default_weights.mhw' \
	'/makehuman/data/targets/macrodetails/' '/makehuman/data/targets/head/'
git checkout -q "$COMMIT"
echo "MakeHuman assets at $DEST (commit $COMMIT)"
