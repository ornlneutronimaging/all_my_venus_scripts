#!/bin/bash
# Launch the rustpix GUI from the pixi-managed dev repo.
# First launch compiles the release binary, which can take several minutes;
# later launches reuse the cached build and start quickly.

RUSTPIX_REPO="/gpfs/neutronsfs/instruments/VENUS/shared/software/git/rustpix"

if ! command -v pixi &> /dev/null; then
    echo "ERROR: pixi not found in PATH" >&2
    exit 1
fi

exec pixi run --manifest-path "${RUSTPIX_REPO}/pyproject.toml" gui
