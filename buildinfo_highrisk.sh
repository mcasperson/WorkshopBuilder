#!/usr/bin/env bash
set -euo pipefail

# Name of the Octopus space (override with --space)
SPACE="Scratchpad"
while [[ $# -gt 0 ]]; do
  case "$1" in
    --space)
      if [[ $# -lt 2 || -z "$2" ]]; then
        echo "--space requires a value" >&2
        exit 1
      fi
      SPACE="$2"
      shift 2
      ;;
    --space=*)
      SPACE="${1#--space=}"
      shift
      ;;
    *)
      echo "Unknown argument: $1" >&2
      echo "Usage: $0 [--space <space name>]" >&2
      exit 1
      ;;
  esac
done

octopus build-information upload \
  --space "$SPACE" \
  --package-id "com.octopus:octopub-frontend" \
  --version "20260721.659.1" \
  --file "buildinfo_highrisk.json" \
  --overwrite-mode "overwrite"