#!/usr/bin/env bash
# Runs every demo_*.sh script in this directory, in alphabetical order.
# A failing script is reported but does not stop the remaining scripts.
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SELF="$(basename "${BASH_SOURCE[0]}")"

# Some demo scripts reference files by relative path, so run from this directory
cd "$SCRIPT_DIR"

FAILED=()
PASSED=()

for script in demo_*.sh; do
  [[ "$script" == "$SELF" ]] && continue

  echo "##### Running $script #####"
  if bash "./$script"; then
    PASSED+=("$script")
  else
    echo "##### $script failed with exit code $? #####" >&2
    FAILED+=("$script")
  fi
done

echo
echo "##### Summary #####"
echo "Passed: ${#PASSED[@]}"
# The ${arr[@]+...} form avoids "unbound variable" errors for empty arrays
# under set -u in bash 3.2 (the default bash on macOS)
for s in ${PASSED[@]+"${PASSED[@]}"}; do echo "  $s"; done
echo "Failed: ${#FAILED[@]}"
for s in ${FAILED[@]+"${FAILED[@]}"}; do echo "  $s"; done

[[ ${#FAILED[@]} -eq 0 ]]
