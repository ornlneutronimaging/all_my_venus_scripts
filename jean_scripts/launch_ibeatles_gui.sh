#!/bin/bash
# Launch the iBeatles GUI from the pixi-managed dev repo.
# Any arguments are forwarded to iBeatles.

IBEATLES_REPO="/gpfs/neutronsfs/instruments/VENUS/shared/software/git/iBeatles"

if ! command -v pixi &> /dev/null; then
    echo "ERROR: pixi not found in PATH" >&2
    exit 1
fi

exec pixi run --manifest-path "${IBEATLES_REPO}/pyproject.toml" start "$@"
