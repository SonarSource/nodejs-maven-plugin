#!/usr/bin/env bash
# Finds the newest Autoscan worker image in the shared-services-prod ECR registry, so that the smoke test
# follows production without a pinned digest.
#
# That registry only holds the master builds that Autoscan promotes for deployment, tagged with their build
# number. The highest build number is the build that production runs, or the one being rolled out to it.
#
# Needs AWS credentials that can describe the images (sonarsource-iam#2738).
# Writes the image reference and its build number as GitHub step outputs, and a summary.
#
# Usage: resolve-autoscan-production.sh
set -euo pipefail

registry_id=514420625451
registry="$registry_id.dkr.ecr.eu-central-1.amazonaws.com"
repository=autoscan/workerforuncompiled
# Autoscan does not rebuild the worker for every change, but a newest image older than this is suspicious.
max_age_days=${AUTOSCAN_IMAGE_MAX_AGE_DAYS:-30}

# JSON output merges all pages before the query is applied.
images=$(aws ecr describe-images --registry-id "$registry_id" --repository-name "$repository" \
  --filter tagStatus=TAGGED \
  --query 'imageDetails[].{digest: imageDigest, tags: imageTags, pushedAt: imagePushedAt}' --output json)

# The highest build number, considering only numeric build-number tags. Build numbers grow with every build,
# so they order the builds even when the promotion order or push times differ.
newest=$(jq -r '
  [.[] | . as $image | (.tags // [])[] | select(test("^[0-9]+$"))
    | {build: ., digest: $image.digest, pushedAt: ($image.pushedAt | tostring)}]
  | sort_by(.build | tonumber)
  | last // empty | "\(.build) \(.digest) \(.pushedAt)"' <<< "$images")
if [[ -z $newest ]]; then
  echo "::error::No worker image with a build-number tag in $registry/$repository."
  exit 1
fi
read -r build digest pushed_at <<< "$newest"

# The age check only warns, so a timestamp that date cannot read must not stop the job.
if pushed_epoch=$(date -u -d "$pushed_at" +%s 2> /dev/null); then
  age_days=$(( ($(date -u +%s) - pushed_epoch) / 86400 ))
  if (( age_days > max_age_days )); then
    echo "::warning::The newest Autoscan worker image (build $build) is $age_days days old."
  fi
else
  age_days=unknown
  echo "::warning::Could not read the push time of build $build, so its age was not checked."
fi

image="$registry/$repository:$build@$digest"
echo "Newest Autoscan worker image: build $build, pushed at $pushed_at: $image"
{
  echo "image=$image"
  echo "build=$build"
} >> "${GITHUB_OUTPUT:-/dev/null}"
{
  echo '### Autoscan production'
  echo
  echo "- Build \`$build\`, promoted at $pushed_at (age in days: $age_days)"
  echo "- Image: \`$image\`"
  echo
} >> "${GITHUB_STEP_SUMMARY:-/dev/null}"
