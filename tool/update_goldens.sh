#!/usr/bin/env bash
# Records the goldens on Linux (the update-goldens workflow) for the current
# branch and copies them into test/goldens/. Review the PNGs, then commit.
#
#   tool/update_goldens.sh
#
# Needs gh, signed in, and the branch pushed.
set -euo pipefail

branch=$(git branch --show-current)
echo "Recording goldens on Linux for $branch"
gh workflow run update-goldens.yml --ref "$branch"
sleep 5
run=$(gh run list --workflow update-goldens.yml --branch "$branch" --limit 1 \
  --json databaseId --jq '.[0].databaseId')
gh run watch "$run" --exit-status

out=$(mktemp -d)
gh run download "$run" --name goldens-linux --dir "$out"
cp "$out"/*.png test/goldens/
rm -rf "$out"
git status --short test/goldens
