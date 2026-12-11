#!/usr/bin/env bash
# Extracts the compressed runtimes from the built nodejs-runtime JAR so the smoke-test jobs test the
# exact binaries that are published, not a fresh download.
#
# Usage: prepare-runtimes.sh <output directory>
set -euo pipefail

output_dir=${1:?Usage: prepare-runtimes.sh <output directory>}

# Keep in sync with the smoke-test matrix in .github/workflows/build.yml. A packaged runtime without a
# smoke test, or a smoke test without a packaged runtime, fails here.
expected_flavors=(darwin-arm64 darwin-x64 linux-arm64 linux-arm64-musl linux-x64 linux-x64-musl win-x64)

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
expected=$(printf '%s\n' "${expected_flavors[@]}" | sort)
if [[ $packaged_flavors != "$expected" ]]; then
  echo 'Packaged runtimes do not match the smoke-test matrix.' >&2
  diff <(echo "$expected") <(echo "$packaged_flavors") >&2 || true
  exit 1
fi

{
  echo '### Runtime artifact under test'
  echo
  echo "| File | SHA-256 |"
  echo "| --- | --- |"
  echo "| \`$(basename "$jar")\` | \`$(sha256sum "$jar" | cut -d ' ' -f 1)\` |"
  for flavor in "${expected_flavors[@]}"; do
    for xz in "$output_dir/runtimes/$flavor"/*.xz "$output_dir/runtimes/$flavor"/bin/*.xz; do
      echo "| \`${xz#"$output_dir"/}\` | \`$(sha256sum "$xz" | cut -d ' ' -f 1)\` |"
    done
  done
} | tee -a "${GITHUB_STEP_SUMMARY:-/dev/null}"
