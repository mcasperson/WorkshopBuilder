#!/usr/bin/env bash
# Runs every demo_*.sh script in this directory, in alphabetical order.
# A failing script is reported but does not stop the remaining scripts.
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SELF="$(basename "${BASH_SOURCE[0]}")"

# Optional --space <name> is passed through to every demo script
SPACE_ARGS=()
while [[ $# -gt 0 ]]; do
  case "$1" in
    --space)
      if [[ $# -lt 2 || -z "$2" ]]; then
        echo "--space requires a value" >&2
        exit 1
      fi
      SPACE_ARGS=(--space "$2")
      shift 2
      ;;
    --space=*)
      SPACE_ARGS=(--space "${1#--space=}")
      shift
      ;;
    *)
      echo "Unknown argument: $1" >&2
      echo "Usage: $0 [--space <space name>]" >&2
      exit 1
      ;;
  esac
done

# Some demo scripts reference files by relative path, so run from this directory
cd "$SCRIPT_DIR"

FAILED=()
PASSED=()

for script in demo_*.sh; do
  [[ "$script" == "$SELF" ]] && continue

  echo "##### Running $script #####"
  if bash "./$script" ${SPACE_ARGS[@]+"${SPACE_ARGS[@]}"}; then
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
