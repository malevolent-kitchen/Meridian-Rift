#!/bin/bash

#Run this in the repo root after compiling
#First arg is path to where you want to deploy
#creates a work tree free of everything except what's necessary to run the game

#second arg is working directory if necessary
if [[ $# -eq 2 ]] ; then
  cd $2
fi

mkdir -p \
    $1/_maps \
    $1/build/behavior_trees \
    $1/build/navmaps \
    $1/code/datums/greyscale/json_configs \
    $1/data/spritesheets \
    $1/icons \
    $1/sound/runtime \
    $1/strings \
    $1/tgui/public \

if [ -d ".git" ]; then
  mkdir -p $1/.git/logs
  cp -r .git/logs/* $1/.git/logs/
fi
# @mod ADDITION START - Include modular icons, JSON configs, maps and text resources.
find modular/ -type f \( -name '*.dmi' -o -name '*.json' -o -name '*.dmm' -o -name '*.txt' -o -path '*/sound/ambience/*.ogg' \) -exec cp --parents -t "$1" {} +
# @mod ADDITION END

cp tgstation.dmb tgstation.rsc $1/
cp -r _maps/* $1/_maps/
cp -r build/behavior_trees/* $1/build/behavior_trees/
cp -r build/navmaps/* $1/build/navmaps/
cp -r code/datums/greyscale/json_configs/* $1/code/datums/greyscale/json_configs/
cp -r icons/* $1/icons/
cp -r sound/runtime/* $1/sound/runtime/
cp -r strings/* $1/strings/
cp -r tgui/public/* $1/tgui/public/

#remove .dm files from _maps

#this regrettably doesn't work with windows find
#find $1/_maps -name "*.dm" -type f -delete

#dlls on windows
if [ "$(uname -o)" = "Msys" ]; then
	cp ./*.dll $1/
# @mod ADDITION START - DOGMOS
else
	for library in libdogmos_in_process.so libmeridian_painting_store.so; do
		if [[ -f $library ]]; then
			cp "$library" "$1/" || exit 1
		fi
	done
# @mod ADDITION END
fi
