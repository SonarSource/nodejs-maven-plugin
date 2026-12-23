#!/usr/bin/env bash
# Extracts the compressed runtimes from the built nodejs-runtime JAR so the smoke-test jobs test the
# exact binaries that are published, not a fresh download.
#
# The smoke-test jobs are created from the same matrix file, so a packaged runtime without a smoke test,
# or a smoke test without a packaged runtime, fails here.
#
# Usage: prepare-runtimes.sh <matrix file> <output directory>
set -euo pipefail

usage='Usage: prepare-runtimes.sh <matrix file> <output directory>'
matrix_file=${1:?$usage}
output_dir=${2:?$usage}

if ! jq -e '.include | length > 0 and all(.environment and .flavor and .runner)' "$matrix_file" > /dev/null; then
  echo "$matrix_file must list smoke tests under \"include\", each with an environment, flavor and runner." >&2
  exit 1
fi
matrix_dir=$(dirname "$matrix_file")
while read -r dockerfile; do
  if [[ ! -f "$matrix_dir/$dockerfile" ]]; then
    echo "$matrix_file refers to $dockerfile, which does not exist in $matrix_dir." >&2
    exit 1
  fi
done < <(jq -r '.include[].dockerfile // empty' "$matrix_file" | sort -u)

shopt -s nullglob
jars=()
for jar in runtime/target/nodejs-runtime-*.jar; do
  case $jar in
    *-sources.jar | *-javadoc.jar) ;;
    *) jars+=("$jar") ;;
  esac
done
if [[ ${#jars[@]} -ne 1 ]]; then
  echo "Expected exactly one nodejs-runtime JAR in runtime/target, found ${#jars[@]}." >&2
  exit 1
fi
jar=${jars[0]}

mkdir -p "$output_dir"
unzip -q "$jar" 'runtimes/*' -d "$output_dir"

packaged_flavors=$(find "$output_dir/runtimes" -mindepth 1 -maxdepth 1 -type d -exec basename {} \; | sort)
tested_flavors=$(jq -r '.include[].flavor' "$matrix_file" | sort -u)
if [[ $packaged_flavors != "$tested_flavors" ]]; then
  echo "Packaged runtimes do not match the smoke tests in $matrix_file (< tested, > packaged):" >&2
  diff <(echo "$tested_flavors") <(echo "$packaged_flavors") >&2 || true
  exit 1
fi

# The Autoscan pull role only trusts master (sonarsource-iam#2738), so other runs skip the Autoscan rows.
# The remaining rows still cover every packaged runtime.
if [[ ${SMOKE_TEST_AUTOSCAN:-false} == true ]]; then
  matrix=$(jq -c . "$matrix_file")
else
  matrix=$(jq -c 'del(.include[] | select(.autoscan))' "$matrix_file")
  echo 'Skipping the Autoscan smoke test: the Autoscan pull role only trusts master.' \
    | tee -a "${GITHUB_STEP_SUMMARY:-/dev/null}"
fi
if [[ $(jq -r '.include[].flavor' <<< "$matrix" | sort -u) != "$packaged_flavors" ]]; then
  echo 'Without the Autoscan rows, the smoke tests no longer cover every packaged runtime.' >&2
  exit 1
fi

# Hand the validated matrix to the smoke-test jobs.
if [[ -n ${GITHUB_OUTPUT:-} ]]; then
  echo "matrix=$matrix" >> "$GITHUB_OUTPUT"
fi

{
  echo '### Runtime artifact under test'
  echo
  echo "| File | SHA-256 |"
  echo "| --- | --- |"
  echo "| \`$(basename "$jar")\` | \`$(sha256sum "$jar" | cut -d ' ' -f 1)\` |"
  for flavor in $packaged_flavors; do
    for xz in "$output_dir/runtimes/$flavor"/*.xz "$output_dir/runtimes/$flavor"/bin/*.xz; do
      echo "| \`${xz#"$output_dir"/}\` | \`$(sha256sum "$xz" | cut -d ' ' -f 1)\` |"
    done
  done
} | tee -a "${GITHUB_STEP_SUMMARY:-/dev/null}"
