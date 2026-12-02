#!/usr/bin/env bash
set -euo pipefail

# Paste the full prompt between the EOF markers. Separate individual prompts
# with a line containing only three dashes (---). Each segment is run as its
# own call to the workshopbuilder image, in order.
read -r -d '' FULL_PROMPT <<'EOF' || true
Create a Kubernetes project called "Web App", and then:
* Add a step called `Check for web-app-secret` before the existing YAML deployment step that checks for the presence of a Kubernetes secret named "web-app-secret" using a "Run a kubectl script" step.
    * Retry the check inside a bash loop 30 times. This allows the script to check every replica of the mock Kubernetes cluster for the secret. Do not sleep as part of the loop.
    * The step must run against the "Kubernetes" target tag.
    * Use the namespace "#{Octopus.Environment.Name | ToLower | Replace "[^A-Za-z0-9]" -}#{if Octopus.Deployment.Tenant.Name}#{Octopus.Deployment.Tenant.Name | ToLower | Replace "[^A-Za-z0-9]" -}#{/if}".
    * Uses the "Hosted Ubuntu" worker pool
    * The step runs the "octopusdeploy/worker-tools:6.5.0-ubuntu.22.04" execution container from the "Docker Hub" feed with anonymous authentication.
    * If the secret does not exist, exit with an error.
* The project must require a tenant to run.
* Create 3 tenants named "APAC", "EMEA", and "AMER" that can run the project.
* Create a kubernetes target and scope it to the tenants.

---

Create a runbook called "Create Secret" in the project "Web App" with the description "Creates the secret required by the Web App deployment."
* The runbook must include a step to create the secret called "web-app-secret" by deploying a secret YAML resource. Include a dummy value for the data.
* The step runs the "octopusdeploy/worker-tools:6.5.0-ubuntu.22.04" execution container from the "Docker Hub" feed with anonymous authentication.
* The step uses the "Hosted Ubuntu" worker pool.
* Disable server side apply.
* Disable step verification.
* The step runs against the "Kubernetes" target tag.
* The step runs in the namespace "#{Octopus.Environment.Name | ToLower | Replace "[^A-Za-z0-9]" -}#{if Octopus.Deployment.Tenant.Name}#{Octopus.Deployment.Tenant.Name | ToLower | Replace "[^A-Za-z0-9]" -}#{/if}".
* Enable retries on the step.
* The runbook must require a tenant to run.
* The runbook is scoped to the "Development", "Test", and "Production" environments.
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
