#!/usr/bin/env bash
# vim: set ft=sh:
#
# Regression check for config/waybar/custom/cpu.sh: the second tick (once a
# previous /proc/stat sample exists) must report a numeric overall percentage.
# An unparenthesised ternary inside awk's printf was once parsed as output
# redirection, leaving the bar showing "CPU: %".
# Run directly; exits non-zero on any mismatch.

set -u
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
repo_root="$(cd "$here/../../.." && pwd)"

state_dir=$(mktemp -d)
trap 'rm -rf "$state_dir"' EXIT

script="$repo_root/config/waybar/custom/cpu.sh"
XDG_RUNTIME_DIR="$state_dir" bash "$script" >/dev/null
out=$(XDG_RUNTIME_DIR="$state_dir" bash "$script" 2>&1)
text=$(jq -r '.text' <<<"$out")
spark=$(jq -r '.tooltip | split("\n")[0]' <<<"$out")

fail=0
if [[ "$text" =~ ^CPU:\ [0-9]+%$ ]]; then
  echo "OK: cpu.sh bar text is the overall percentage only"
else
  echo "FAIL: cpu.sh text (got '$text')"
  fail=1
fi
if [[ "$spark" =~ ^[▁▂▃▄▅▆▇█]+$ ]]; then
  echo "OK: cpu.sh tooltip starts with the per-core sparkline"
else
  echo "FAIL: cpu.sh tooltip sparkline (got '$spark')"
  fail=1
fi
exit "$fail"
