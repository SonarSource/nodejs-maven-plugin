#!/usr/bin/env bash
# Finds the Autoscan worker image that is deployed in production now, so that the smoke test follows
# production without a pinned digest.
#
# Each production deployment of the uncompiled worker adds a new tag to the deployed image, in the form
# prod-<UTC timestamp>-<build number>, for example prod-20261217T092700Z-10525 (sonarcloud-autoscan#1242).
# The tags in this ECR repository are immutable, so the newest prod-* tag points to the build in production.
#
# Needs AWS credentials that can describe the images (sonarsource-iam#2579).
# Writes the image reference and its tag as GitHub step outputs, and a summary.
#
# Usage: resolve-autoscan-production.sh
set -euo pipefail

registry_id=982534363626
registry="$registry_id.dkr.ecr.eu-central-1.amazonaws.com"
repository=autoscan/workerforuncompiled
# Autoscan does not always redeploy the worker, but a tag older than this probably means that tagging broke.
max_age_days=${AUTOSCAN_PROD_TAG_MAX_AGE_DAYS:-30}

# JSON output merges all pages before the query is applied.
images=$(aws ecr describe-images --registry-id "$registry_id" --repository-name "$repository" \
  --filter tagStatus=TAGGED --query 'imageDetails[].{digest: imageDigest, tags: imageTags}' --output json)

newest=$(jq -r '
  [.[] | .digest as $digest | .tags[]? | select(test("^prod-[0-9]{8}T[0-9]{6}Z-[0-9]+$")) | {tag: ., digest: $digest}]
  | sort_by([(.tag | split("-")[1]), (.tag | split("-")[2] | tonumber)])
  | last // empty | "\(.tag) \(.digest)"' <<< "$images")
if [[ -z $newest ]]; then
  echo "::error::No prod-* tag in $repository yet. Autoscan adds one at each production deployment of the worker (sonarcloud-autoscan#1242)."
  exit 1
fi
read -r tag digest <<< "$newest"
build=${tag##*-}

# prod-20261217T092700Z-10525 -> 2026-12-17T09:27:00Z
stamp=${tag#prod-}
stamp=${stamp%%-*}
deployed_at="${stamp:0:4}-${stamp:4:2}-${stamp:6:2}T${stamp:9:2}:${stamp:11:2}:${stamp:13:2}Z"
# The age check only warns, so a timestamp that date cannot read must not stop the job.
if deployed_epoch=$(date -u -d "$deployed_at" +%s 2> /dev/null); then
  age_days=$(( ($(date -u +%s) - deployed_epoch) / 86400 ))
  if (( age_days > max_age_days )); then
    echo "::warning::The newest prod-* tag ($tag) is $age_days days old. Check that the Autoscan production deployments still add the tag (sonarcloud-autoscan#1242)."
  fi
else
  age_days=unknown
  echo "::warning::Could not read the deployment time of $tag, so its age was not checked."
fi

image="$registry/$repository:$tag@$digest"
echo "Autoscan production runs build $build, deployed at $deployed_at: $image"
{
  echo "image=$image"
  echo "tag=$tag"
  echo "build=$build"
} >> "${GITHUB_OUTPUT:-/dev/null}"
{
  echo '### Autoscan production'
  echo
  echo "- Build \`$build\`, deployed to production at $deployed_at (age in days: $age_days)"
  echo "- Image: \`$image\`"
  echo
} >> "${GITHUB_STEP_SUMMARY:-/dev/null}"
