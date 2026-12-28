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
# @mod ADDITION START - Include modular runtime assets missing from the test job's sparse checkout.
find modular/ -type f \( -name '*.dmi' -o -name '*.json' -o -name '*.dmm' -o -name '*.txt' -o -path '*/sound/ambience/*.ogg' \) -exec cp --parents -t "$1" {} +
# @mod ADDITION END
