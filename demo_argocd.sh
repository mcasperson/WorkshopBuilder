docker run --rm  --pull always \
  -v workshopbuilder-data:/var/lib/azurite \
  -e ANTHROPIC_API_KEY \
  -e OCTOPUS_CLI_API_KEY \
  -e OCTOPUS_CLI_SERVER \
  -e MOCKGIT_API_URL \
  -e MOCKGIT_API_KEY \
  -e PROMPT_SUFFIX=" The current space is \"Scratchpad\"." \
  ghcr.io/mcasperson/workshopbuilder:latest \
  --query "Create an Argo CD Manifest Update project called \"Argo CD Manifest Update\" with the slug \"argo-cd-octopub-manifest\" using a Git Connection called \"Mock\" with a random username and the allowed repository \"https://gitmock.mcasperson.com/*\". Replace all references to \"https://mockgit.octopusdemos.com\" with \"https://gitmock.mcasperson.com\""