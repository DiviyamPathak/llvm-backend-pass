#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
BUILD_DIR="${REPO_ROOT}/build"
DEFAULT_INPUT="${REPO_ROOT}/samples/backend_demo.ll"
INPUT_IR="${1:-${DEFAULT_INPUT}}"
WORK_DIR="${2:-${BUILD_DIR}/run}"
COMPARE_DIR="${WORK_DIR}/compare"
BIN_DIR="${WORK_DIR}/bin"
DRIVER_SOURCE="${REPO_ROOT}/samples/backend_demo_driver.c"
RUN_ITERATIONS="${RUN_ITERATIONS:-1000}"

if [[ ! -f "${DRIVER_SOURCE}" ]]; then
  echo "Driver source not found: ${DRIVER_SOURCE}" >&2
  exit 1
fi

if command -v clang >/dev/null 2>&1; then
  C_COMPILER="${CC:-clang}"
elif command -v cc >/dev/null 2>&1; then
  C_COMPILER="${CC:-cc}"
else
  echo "No C compiler found. Install clang or set CC." >&2
  exit 1
fi

measure_average_runtime_ns() {
  local binary="$1"
  local iterations="$2"
  local start_ns end_ns i

  start_ns="$(date +%s%N)"
  i=0
  while (( i < iterations )); do
    "${binary}" >/dev/null
    ((i += 1))
  done
  end_ns="$(date +%s%N)"

  echo $(((end_ns - start_ns) / iterations))
}

"${SCRIPT_DIR}/compare_outputs.sh" "${INPUT_IR}" "${COMPARE_DIR}"

mkdir -p "${BIN_DIR}"

"${C_COMPILER}" "${DRIVER_SOURCE}" "${COMPARE_DIR}/baseline.s" \
  -o "${BIN_DIR}/baseline"
"${C_COMPILER}" "${DRIVER_SOURCE}" "${COMPARE_DIR}/plugin.s" \
  -o "${BIN_DIR}/plugin"

BASELINE_RESULT="$("${BIN_DIR}/baseline")"
PLUGIN_RESULT="$("${BIN_DIR}/plugin")"

echo
echo "Baseline result: ${BASELINE_RESULT}"
echo "Plugin result: ${PLUGIN_RESULT}"

if [[ "${BASELINE_RESULT}" == "${PLUGIN_RESULT}" ]]; then
  echo "Runtime results match."
else
  echo "Runtime results differ."
fi

BASELINE_SIZE="$(stat -c%s "${BIN_DIR}/baseline")"
PLUGIN_SIZE="$(stat -c%s "${BIN_DIR}/plugin")"
BASELINE_AVG_NS="$(measure_average_runtime_ns "${BIN_DIR}/baseline" \
  "${RUN_ITERATIONS}")"
PLUGIN_AVG_NS="$(measure_average_runtime_ns "${BIN_DIR}/plugin" \
  "${RUN_ITERATIONS}")"
SIZE_DELTA="$((PLUGIN_SIZE - BASELINE_SIZE))"
RUNTIME_DELTA_NS="$((PLUGIN_AVG_NS - BASELINE_AVG_NS))"
SIZE_DELTA_PCT="$(awk -v base="${BASELINE_SIZE}" -v value="${PLUGIN_SIZE}" \
  'BEGIN { if (base == 0) { print "n/a"; } else { printf "%.2f", ((value - base) / base) * 100; } }')"
RUNTIME_DELTA_PCT="$(awk -v base="${BASELINE_AVG_NS}" -v value="${PLUGIN_AVG_NS}" \
  'BEGIN { if (base == 0) { print "n/a"; } else { printf "%.2f", ((value - base) / base) * 100; } }')"

echo
echo "Performance metrics (${RUN_ITERATIONS} runs):"
echo "Baseline binary size: ${BASELINE_SIZE} bytes"
echo "Plugin binary size: ${PLUGIN_SIZE} bytes"
echo "Binary size delta: ${SIZE_DELTA} bytes (${SIZE_DELTA_PCT}%)"
echo "Baseline average runtime: ${BASELINE_AVG_NS} ns"
echo "Plugin average runtime: ${PLUGIN_AVG_NS} ns"
echo "Runtime delta: ${RUNTIME_DELTA_NS} ns (${RUNTIME_DELTA_PCT}%)"

echo "Baseline binary: ${BIN_DIR}/baseline"
echo "Plugin binary: ${BIN_DIR}/plugin"
