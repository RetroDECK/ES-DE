#!/bin/bash

set -euo pipefail

### Emulator Entry Update Rules for es_systems.xml.
#
# If the emulator entry in es_systems.xml has changed upstream,
# follow the update rules outlined below.
#
# If the emulator is:
#
# 1. Already present as a RetroDECK component (active entry):
#    - Verify whether its existing entry needs to be updated.
#    - If upstream has changed the invocation (arguments/flags),
#      update the entry to match upstream's implementation.
#    - Keep the entry active (uncommented).
#
# 2. Already present as a RetroDECK component, but commented out:
#    - Update the entry if necessary to match upstream's
#      implementation, but keep it commented out.
#    - This preserves RetroDECK's deliberate disabling
#      (e.g., standalone emulators incompatible with Flatpak).
#
# 3. Not present as a RetroDECK component:
#    - If it's a standalone emulator:
#      add its entry in a commented-out state.
#    - If it's a RetroArch core:
#      add its entry in an active (uncommented) state,
#      treating it as "already present" since RetroDECK
#      includes RetroArch.
#
# An entry update means verifying how the emulator is invoked
# and updating the command invocation, arguments, or any other
# relevant parameters as necessary to match the current
# emulator implementation.
#
# Special case - MAME configuration paths:
# RetroDECK's MAME entries include `-inipath /var/config/mame/ini`
# to point to RetroDECK's Flatpak-sandboxed config paths.
#
# When merging upstream changes:
#    - If upstream removes this path or changes MAME invocation,
#      verify that Flatpak sandbox compatibility is maintained
#      before accepting the change.
#    - If the change is only to arguments/flags but sandbox
#      paths are intact, update to upstream's arguments while
#      preserving sandbox-specific paths.
#
# Ordering convention:
# Within each system's <system> block, list ES-DE/upstream
# entries first, followed by RetroDECK-specific customizations
# (e.g., alternative cores, RetroDECK-only emulators).
#
# This maintains a clear separation between upstream content
# and RetroDECK additions.


### Upstream configuration

UPSTREAM_URL="https://git.es-de.org/application/es-de-frontend"
UPSTREAM_BRANCH="stable-3.5"
UPSTREAM_REF="refs/remotes/upstream/${UPSTREAM_BRANCH}"


### Navigate to the repository

cd "$(dirname "$(realpath "$0")")"


### Verify the working tree

if [[ -n "$(git status --porcelain)" ]]; then
    echo "ERROR: The working tree is not clean."
    echo "Please commit or stash your changes before updating."
    exit 1
fi

CURRENT_BRANCH="$(git branch --show-current)"

if [[ -z "$CURRENT_BRANCH" ]]; then
    echo "ERROR: Detached HEAD detected."
    exit 1
fi

PRE_MERGE_HEAD="$(git rev-parse HEAD)"

echo "Current branch: ${CURRENT_BRANCH}"
echo "Upstream repository: ${UPSTREAM_URL}"
echo "Upstream branch: ${UPSTREAM_BRANCH}"


### Fetch upstream changes

# Fetch into a dedicated reference instead of FETCH_HEAD.
# This prevents background Git operations from overwriting
# the reference before the merge.

echo "Fetching upstream changes..."

git fetch "$UPSTREAM_URL" \
    "refs/heads/${UPSTREAM_BRANCH}:${UPSTREAM_REF}"


### Verify repository history

if ! COMMON_ANCESTOR="$(git merge-base HEAD "$UPSTREAM_REF")"; then
    echo "ERROR: No common ancestor found with upstream."
    echo "The upstream repository history may have been rewritten."
    echo "Aborting to prevent an unsafe merge."
    exit 1
fi

echo "Common ancestor: ${COMMON_ANCESTOR}"


### Merge upstream changes

echo "Merging upstream changes..."

if ! git merge "$UPSTREAM_REF"; then
    echo "ERROR: Upstream merge failed."
    echo "Check git status and resolve any merge conflicts."
    echo "Use 'git merge --abort' to cancel the merge."
    exit 1
fi


### Check RetroDECK-specific configuration files

FILES_TO_CHECK=(
    "resources/systems/linux/es_find_rules.xml"
    "resources/systems/linux/es_systems.xml"
)

echo
echo "Upstream merge completed successfully."
echo
echo "PLEASE CHECK IF ANYTHING IS CHANGED IN:"

for file in "${FILES_TO_CHECK[@]}"; do
    if git diff --quiet "$PRE_MERGE_HEAD" HEAD -- "$file"; then
        echo "  [UNCHANGED] ${file}"
    else
        echo "  [MODIFIED]  ${file}"
    fi
done

echo
echo "Configuration changes introduced by the merge:"
git diff --stat "$PRE_MERGE_HEAD" HEAD -- "${FILES_TO_CHECK[@]}"

echo
echo "Update completed."