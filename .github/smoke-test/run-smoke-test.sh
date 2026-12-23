#!/usr/bin/env bash
# Runs smoke.js with one packaged runtime, either directly on the runner or inside a container image built
# from a Dockerfile (in images/, or an absolute path). The runtime is mounted and started by absolute path,
# so it only finds what the target environment provides.
#
# Usage: run-smoke-test.sh <runtimes directory> <flavor> [Dockerfile, absolute or relative to this directory]
set -euo pipefail

usage='Usage: run-smoke-test.sh <runtimes directory> <flavor> [Dockerfile]'
runtimes_dir=$(cd "${1:?$usage}" && pwd)
flavor=${2:?$usage}
dockerfile=${3:-}
script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
flavor_dir="$runtimes_dir/runtimes/$flavor"

case $flavor in
  linux-x64) platform=linux arch=x64 libc=glibc ;;
  linux-x64-musl) platform=linux arch=x64 libc=musl ;;
  linux-arm64) platform=linux arch=arm64 libc=glibc ;;
  linux-arm64-musl) platform=linux arch=arm64 libc=musl ;;
  darwin-x64) platform=darwin arch=x64 libc=none ;;
  darwin-arm64) platform=darwin arch=arm64 libc=none ;;
  win-x64) platform=win32 arch=x64 libc=none ;;
  *)
    echo "Unknown runtime flavor: $flavor" >&2
    exit 1
    ;;
esac

# Emulation would hide architecture-specific failures, so the runner must match the runtime.
case "$arch:$(uname -m)" in
  x64:x86_64 | x64:amd64 | arm64:aarch64 | arm64:arm64) ;;
  *)
    echo "Runner architecture $(uname -m) does not match runtime architecture $arch." >&2
    exit 1
    ;;
esac

binary_name=bin/node
if [[ $flavor == win-x64 ]]; then
  binary_name=node.exe
fi
version=$(cat "$flavor_dir/version.txt")

# Decompress with Python's standard library, which every runner provides, so the target
# environment needs no extra tools.
# On Windows, python3 can resolve to the Microsoft Store stub, so use python there.
if [[ $platform == win32 ]]; then
  python=python
else
  python=python3
fi
"$python" -c 'import lzma, shutil, sys
with lzma.open(sys.argv[1]) as src, open(sys.argv[2], "wb") as dst:
    shutil.copyfileobj(src, dst)' "$flavor_dir/$binary_name.xz" "$flavor_dir/$binary_name"
chmod 755 "$flavor_dir/$binary_name"

sha256() {
  local file=$1
  if command -v sha256sum > /dev/null; then
    sha256sum "$file" | cut -d ' ' -f 1
  else
    shasum -a 256 "$file" | cut -d ' ' -f 1
  fi
}

summary=${GITHUB_STEP_SUMMARY:-/dev/null}
{
  echo "### $flavor"
  echo
  echo "- Runtime: \`$version\`, binary SHA-256 \`$(sha256 "$flavor_dir/$binary_name")\`"
  echo "- Runner: \`${ImageOS:-unknown} ${ImageVersion:-}\`, \`$(uname -sm)\`"
} | tee -a "$summary"

if [[ -n $dockerfile ]]; then
  dockerfile_path=$dockerfile
  if [[ $dockerfile_path != /* ]]; then
    dockerfile_path="$script_dir/$dockerfile"
  fi
  # The images copy no files, so build with an empty context instead of sending the Dockerfile's directory,
  # which can be large (for example $RUNNER_TEMP with the unpacked runtimes).
  build_context=$(mktemp -d)
  image=$(docker build --quiet --file "$dockerfile_path" "$build_context")
  rmdir "$build_context"
  {
    echo "- Image: built from \`$dockerfile\` (\`$(grep -m 1 '^FROM ' "$dockerfile_path" | cut -d ' ' -f 2)\`), image ID \`$image\`"
    echo
    echo '<details><summary>Installed packages</summary>'
    echo
    echo '```'
    # Records the exact package versions, since packages added at build time can change between runs.
    docker run --rm --entrypoint /bin/sh "$image" -c \
      'if command -v apk > /dev/null; then apk info -v
       elif command -v dpkg-query > /dev/null; then dpkg-query -W -f "\${Package}=\${Version}\n"
       elif command -v rpm > /dev/null; then rpm -qa
       else echo "No supported package manager"; fi' | sort
    echo '```'
    echo
    echo '</details>'
    echo
  } | tee -a "$summary"
  # The smoke test itself runs without network access.
  result=$(docker run --rm --network none \
    --volume "$runtimes_dir/runtimes:/smoke/runtimes:ro" \
    --volume "$script_dir:/smoke/test:ro" \
    --entrypoint "/smoke/runtimes/$flavor/$binary_name" \
    "$image" /smoke/test/smoke.js "$version" "$platform" "$arch" "$libc")
else
  script="$script_dir/smoke.js"
  if command -v cygpath > /dev/null; then
    # node.exe needs a Windows path, not the Git Bash one.
    script=$(cygpath -w "$script")
  fi
  result=$("$flavor_dir/$binary_name" "$script" "$version" "$platform" "$arch" "$libc")
fi

echo "- Result: \`$result\`" | tee -a "$summary"
