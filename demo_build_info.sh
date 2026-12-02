#!/usr/bin/env bash
set -euo pipefail

# Paste the full prompt between the EOF markers. Separate individual prompts
# with a line containing only three dashes (---). Each segment is run as its
# own call to the workshopbuilder image, in order.
read -r -d '' FULL_PROMPT <<'EOF' || true
Create a Script project called "Script App with Build Information", and then:
* Add a Maven feed called "Octopus Maven Feed" pointing to https://octopus-sales-public-maven-repo.s3.ap-southeast-2.amazonaws.com/snapshot with anonymous authentication
* Add a reference package to the script step from the Maven feed "Octopus Maven Feed" with the package ID "com.octopus:octopub-frontend" and fixed version of "20261129.926.1"
EOF

IMAGE="ghcr.io/mcasperson/workshopbuilder:latest"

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

# Shared instructions appended to the end of every prompt
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
COMMON_PROMPT_FILE="$SCRIPT_DIR/common_prompt.txt"
if [[ ! -f "$COMMON_PROMPT_FILE" ]]; then
  echo "Missing $COMMON_PROMPT_FILE" >&2
  exit 1
fi
COMMON_PROMPT="$(cat "$COMMON_PROMPT_FILE")"

run_prompt() {
  docker run --rm --pull always \
    -v workshopbuilder-data:/var/lib/azurite \
    -e ANTHROPIC_API_KEY \
    -e OCTOPUS_CLI_API_KEY \
    -e OCTOPUS_CLI_SERVER \
    -e MOCKGIT_API_URL \
    -e MOCKGIT_API_KEY \
    -e PROMPT_SUFFIX=" The current space is \"$SPACE\"." \
    "$IMAGE" \
    --query "$1"
}

# Trim leading and trailing whitespace (including newlines) from a string
trim() {
  local s="$1"
  s="${s#"${s%%[![:space:]]*}"}"
  s="${s%"${s##*[![:space:]]}"}"
  printf '%s' "$s"
}

# Split FULL_PROMPT into segments on lines that contain only "---"
PROMPTS=()
add_segment() {
  local segment
  segment="$(trim "$1")"
  if [[ -n "$segment" ]]; then
    PROMPTS+=("$segment")
  fi
}

current=""
while IFS= read -r line || [[ -n "$line" ]]; do
  if [[ "$(trim "$line")" == "---" ]]; then
    add_segment "$current"
    current=""
  else
    current+="$line"$'\n'
  fi
done <<< "$FULL_PROMPT"
add_segment "$current"

if [[ ${#PROMPTS[@]} -eq 0 ]]; then
  echo "No prompts found in FULL_PROMPT" >&2
  exit 1
fi

for i in "${!PROMPTS[@]}"; do
  echo "=== Running prompt $((i + 1)) of ${#PROMPTS[@]} ==="
  run_prompt "${PROMPTS[$i]}"$'\n\n'"$COMMON_PROMPT"
done

octopus build-information upload --space "$SPACE" --package-id=com.octopus:octopub-frontend --version=20261129.926.1 --file=buildinfo_example.json --overwrite-mode=OverwriteExisting