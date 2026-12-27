#!/bin/bash
# @mod ADDITION START - Missing native dependencies must fail artifact packaging.
set -euo pipefail
# @mod ADDITION END

mkdir -p \
    $1/icons \
    $1/tgui/public \

cp tgstation.dmb tgstation.rsc $1/
# @mod ADDITION START - Linux test worlds load this alongside their DMB.
cp libmeridian_painting_store.so "$1/"
# @mod ADDITION END
cp -r icons/* $1/icons/
cp -r tgui/public/* $1/tgui/public/
# @mod ADDITION START - The test job's sparse checkout has no modular folders, so the assets deploy.sh copies from them ride in the artifact.
find modular_nova/ -name '*.dmi' -exec cp --parents -t "$1" {} +
find modular_nova/modules/GAGS/json_configs modular_nova/modules/GAGS/nsfw/json_configs -name '*.json' -exec cp --parents -t "$1" {} +
find modular_aphelion/ -name '*.dmi' -exec cp --parents -t "$1" {} +
find modular_aphelion/ -name '*.json' -exec cp --parents -t "$1" {} +
# @mod ADDITION END
