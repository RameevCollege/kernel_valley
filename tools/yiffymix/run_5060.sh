#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
VENV_PY="/srv/storage/docs/VibeCoding/BormoFactory/BormoSongs/ACE-Step-1.5/.venv/bin/python"
ARBITER_CTL="/opt/bormofactory-resources/bin/gpu5060-ctl"

export CUDA_VISIBLE_DEVICES=0
export PYTORCH_CUDA_ALLOC_CONF=expandable_segments:True

exec "$ARBITER_CTL" run \
  --project "kernel-valley" \
  --profile "pedobraz-sdxl" \
  --mode exclusive \
  --timeout 120 \
  --max-runtime 900 \
  -- "$VENV_PY" "$SCRIPT_DIR/generate_art.py" "$@"
