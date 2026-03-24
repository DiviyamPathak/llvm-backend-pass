#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
BUILD_DIR="${REPO_ROOT}/build"
DEFAULT_INPUT="${REPO_ROOT}/samples/backend_demo.ll"
INPUT_IR="${1:-${DEFAULT_INPUT}}"
OUTPUT_DIR="${2:-${BUILD_DIR}/compare}"
PLUGIN_LIB="${BUILD_DIR}/libBackendHeuristicsPlugin.so"
BASELINE_ASM="${OUTPUT_DIR}/baseline.s"
PLUGIN_ASM="${OUTPUT_DIR}/plugin.s"
DIFF_FILE="${OUTPUT_DIR}/diff.txt"

if [[ ! -f "${INPUT_IR}" ]]; then
  echo "Input LLVM IR file not found: ${INPUT_IR}" >&2
  exit 1
fi

"${SCRIPT_DIR}/build_plugin.sh"

mkdir -p "${OUTPUT_DIR}"

llc -march=x86-64 -filetype=asm \
  "${INPUT_IR}" \
  -o "${BASELINE_ASM}"

llc -march=x86-64 -filetype=asm \
  -load "${PLUGIN_LIB}" \
  -regalloc=backend-regalloc \
  "${INPUT_IR}" \
  -o "${PLUGIN_ASM}"

if diff -u "${BASELINE_ASM}" "${PLUGIN_ASM}" > "${DIFF_FILE}"; then
  echo "No differences found."
else
  echo "Differences found."
fi

echo "Input IR: ${INPUT_IR}"
echo "Baseline assembly: ${BASELINE_ASM}"
echo "Plugin assembly: ${PLUGIN_ASM}"
echo "Diff file: ${DIFF_FILE}"
echo
echo "Diff preview:"
sed -n '1,120p' "${DIFF_FILE}"
