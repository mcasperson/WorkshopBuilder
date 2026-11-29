#!/usr/bin/env bash
set -euo pipefail

IMAGE="ghcr.io/mcasperson/workshopbuilder:latest"

# Shared instructions appended to the end of every prompt
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
COMMON_PROMPT_FILE="$SCRIPT_DIR/common_prompt.txt"
if [[ ! -f "$COMMON_PROMPT_FILE" ]]; then
  echo "Missing $COMMON_PROMPT_FILE" >&2
  exit 1
fi
COMMON_PROMPT="$(cat "$COMMON_PROMPT_FILE")"

# Paste the full prompt between the EOF markers. Separate individual prompts
# with a line containing only three dashes (---). Each segment is run as its
# own call to the workshopbuilder image, in order.
read -r -d '' FULL_PROMPT <<'EOF' || true
Create a Kubernetes project called "K8s Web App with Ephemeral Environments", and then:
* Use client side apply in the Kubernetes step (the mock Kubernetes cluster only supports client side apply).
* Disable verification checks in the Kubernetes steps (the mock Kubernetes cluster doesn't support verification checks).
* Enable retries on the K8s deployment step.
* Add support for ephemeral environments, with the Parent Environment and Ephemeral Environment channel both called "Features"

---

Create a token account called "Mock Token".

---

Create a feed called "Docker Hub" pointing to "https://index.docker.io" using anonymous authentication.

---

Create a Kubernetes target with the tag "Kubernetes", the URL https://k8smock.mcasperson.com, attach it to the "Development", "Test", "Production" environments and the "Features" parent environment, using the health check container image "octopusdeploy/worker-tools:6.5.0-ubuntu.22.04" from the "Docker Hub" feed, using the token account, and the "Hosted Ubuntu" worker pool.

Create a runbook called "Provision Environment" in the project "K8s Web App with Ephemeral Environments".
Allow the runbook to be run from the "Features" environment.
Add a "Run a kubectl script" step run against the target tag "Kubernetes" and echo the text "Provisioning the environment" from a bash script.
Run the step from the "Hosted Ubuntu" worker pool.

---

Create a runbook called "Deprovision Environment" in the project "K8s Web App with Ephemeral Environments".
Allow the runbook to be run from the "Features" environment.
Add a "Run a kubectl script" step run against the target tag "Kubernetes" and echo the text "Deprovisioning the environment" from a bash script.
Run the step from the "Hosted Ubuntu" worker pool.
EOF

run_prompt() {
  docker run --rm \
    -v workshopbuilder-data:/var/lib/azurite \
    -e ANTHROPIC_API_KEY \
    -e OCTOPUS_CLI_API_KEY \
    -e OCTOPUS_CLI_SERVER \
    -e MOCKGIT_API_URL \
    -e MOCKGIT_API_KEY \
    -e PROMPT_SUFFIX=" The current space is \"Scratchpad\"." \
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

# Pull once up front rather than on every run
docker pull "$IMAGE"

for i in "${!PROMPTS[@]}"; do
  echo "=== Running prompt $((i + 1)) of ${#PROMPTS[@]} ==="
  run_prompt "${PROMPTS[$i]}"$'\n\n'"$COMMON_PROMPT"
done
