#!/bin/sh

#Project dependencies file
#Final authority on what's required to fully build the project

# byond version. Also must be updated in .tgs.yml
export BYOND_MAJOR=516
export BYOND_MINOR=1689

#rust_g git tag
export RUST_G_VERSION=7.0.0

# Bun version
export BUN_VERSION=1.3.5

# SpacemanDMM git tag
export SPACEMAN_DMM_VERSION=suite-1.11

# Python version for mapmerge and other tools
export PYTHON_VERSION=3.11.0

#dreamluau repo
export DREAMLUAU_REPO="tgstation/dreamluau"

#dreamluau git tag
export DREAMLUAU_VERSION=0.1.2

# APHELION EDIT ADDITION START - Fresh TGS installs got the newest Rust, and 1.100 can't build dreamluau 0.1.2
#rust toolchain for the TGS rust-g and dreamluau builds
export RUST_VERSION=1.99.1

# APHELION EDIT ADDITION END
#dogmos repo - our fork of Putnam3145/auxmos
export DOGMOS_REPO="AphelionDevelopment/aphelion-dogmos"

#dogmos git ref. Branch for now; cut a tag once the fork stabilises.
export DOGMOS_VERSION=dogmos

#hypnagogic repo
export CUTTER_REPO=spacestation13/hypnagogic

#hypnagogic git tag
export CUTTER_VERSION=v5.0.1

