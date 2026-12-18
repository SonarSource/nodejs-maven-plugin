#!/usr/bin/env bash
# Finds the Autoscan worker image that is deployed in production now, so that the smoke test follows
# production without a pinned digest.
#
# 1. The latest successful deployment to the Autoscan production environment gives a commit.
# 2. The BuildNumber status of that commit gives the image tag.
# 3. The ECR registry gives the digest of that tag.
#
# Needs GH_TOKEN with read access to the Autoscan repository, and AWS credentials that can describe the image.
# Writes the image reference and its provenance as GitHub step outputs.
#
# Usage: resolve-autoscan-production.sh
set -euo pipefail

repository=SonarSource/sonarcloud-autoscan
environment=${AUTOSCAN_ENVIRONMENT:-Prod}
registry=982534363626.dkr.ecr.eu-central-1.amazonaws.com
image_repository=autoscan/workerforuncompiled

deployment='' commit=''
while IFS=' ' read -r id sha; do
  # Statuses are listed newest first: the first one is the deployment's current state.
  state=$(gh api "repos/$repository/deployments/$id/statuses?per_page=1" --jq '.[0].state // empty')
  if [[ $state == success ]]; then
    deployment=$id commit=$sha
    break
  fi
done < <(gh api "repos/$repository/deployments?environment=$environment&per_page=30" --jq '.[] | "\(.id) \(.sha)"')

if [[ -z $deployment ]]; then
  echo "No successful $environment deployment found in the last 30 deployments of $repository." >&2
  exit 1
fi

build=$(gh api "repos/$repository/commits/$commit/statuses?per_page=100" \
  --jq '[.[] | select(.context == "BuildNumber")][0].description // empty')
if [[ ! $build =~ ^[0-9]+$ ]]; then
  echo "Commit $commit of $environment deployment $deployment has no valid BuildNumber status: '$build'." >&2
  exit 1
fi

digest=$(aws ecr describe-images --repository-name "$image_repository" --image-ids "imageTag=$build" \
  --query 'imageDetails[0].imageDigest' --output text)
if [[ ! $digest =~ ^sha256:[0-9a-f]{64}$ ]]; then
  echo "No image $image_repository:$build in $registry (got '$digest')." >&2
  exit 1
fi

image="$registry/$image_repository:$build@$digest"
echo "Autoscan $environment runs build $build (deployment $deployment, commit $commit): $image"
{
  echo "image=$image"
  echo "build=$build"
  echo "deployment=$deployment"
  echo "commit=$commit"
} >> "${GITHUB_OUTPUT:-/dev/null}"
