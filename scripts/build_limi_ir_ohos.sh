#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
LIMI_IR_DIR="${LIMI_IR_DIR:-${ROOT_DIR}/../Limi-IR}"
TARGETS="${1:-all}"

if [[ ! -f "${LIMI_IR_DIR}/scripts/build_ohos.sh" ]]; then
  echo "Error: Limi-IR checkout not found at ${LIMI_IR_DIR}" >&2
  echo "Set LIMI_IR_DIR=/path/to/Limi-IR or clone https://github.com/limi-app/Limi-IR next to Limi-Harmony." >&2
  exit 1
fi

bash "${LIMI_IR_DIR}/scripts/build_ohos.sh" \
  --out-libs-dir "${ROOT_DIR}/entry/libs" \
  --targets "${TARGETS}"
