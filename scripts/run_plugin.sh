#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
BUILD_DIR="${REPO_ROOT}/build"
DEFAULT_INPUT="${REPO_ROOT}/samples/backend_demo.ll"
INPUT_IR="${1:-${DEFAULT_INPUT}}"
OUTPUT_ASM="${2:-${BUILD_DIR}/backend_demo.s}"
PLUGIN_LIB="${BUILD_DIR}/libBackendHeuristicsPlugin.so"

if [[ ! -f "${INPUT_IR}" ]]; then
  echo "Input LLVM IR file not found: ${INPUT_IR}" >&2
  exit 1
fi

"${SCRIPT_DIR}/build_plugin.sh"

mkdir -p "$(dirname "${OUTPUT_ASM}")"

llc -march=x86-64 -filetype=asm \
  -load "${PLUGIN_LIB}" \
  -regalloc=backend-regalloc \
  "${INPUT_IR}" \
  -o "${OUTPUT_ASM}"

echo "Input IR: ${INPUT_IR}"
echo "Assembly output: ${OUTPUT_ASM}"
echo
echo "Assembly preview:"
sed -n '1,80p' "${OUTPUT_ASM}"
