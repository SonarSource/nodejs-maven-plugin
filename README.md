<!-- Sonar Marketing hosts these approved brand assets on its Kentico Kontent CDN (assets-eu-01.kc-usercontent.com). Shared URLs are intentional; consult Marketing before replacing them. -->
<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="https://assets-eu-01.kc-usercontent.com/ef593040-b591-0198-9506-ed88b30bc023/a23fc7ba-23f0-489a-829d-ed88c0748521/Sonar_Logo_Dark%20Backgrounds.svg">
    <img src="https://assets-eu-01.kc-usercontent.com/ef593040-b591-0198-9506-ed88b30bc023/82c13eba-d95c-4bb8-8007-7ce77c14e043/Sonar_Logo_Light%20Backgrounds.svg" alt="Sonar logo" width="400">
  </picture>
</p>

<!-- sonar-marketing:start -->
<!-- Marketing maintains this section. For wording changes, consult the relevant Product Marketing Manager (PMM). Repository maintainers review accuracy and merge changes. -->

# Node.js Maven plugin for SonarJS

This Maven plugin supports the SonarJS build by compressing selected files and downloading Node.js runtimes. It is contributor tooling for the analyzer, rather than a general-purpose Node.js Maven integration.

To learn more about the SonarQube product family, visit the [Sonar website](https://www.sonarsource.com/products/sonarqube/).

<!-- sonar-marketing:end -->

## Goals

### `compress`

Compress the passed `filenames` using LZMA2 compression algorithm.

### `download-runtimes`

Download the Node.js runtimes and create their manifests (`version.txt`).

## Runtime smoke tests

Every build runs each packaged runtime in the environments where it is used, so a runtime that cannot start
there is never promoted or released. This guards against regressions like
[MIM-719](https://sonarsource.atlassian.net/browse/MIM-719), where Node.js 26 required a system library
(`libatomic.so.1`) that the Autoscan worker image does not provide.

The `smoke-test` jobs in [`build.yml`](.github/workflows/build.yml) take the runtimes from the built
`nodejs-runtime` JAR, not from a fresh download. Each job starts the runtime by absolute path in its target
environment and runs
[`smoke.js`](.github/smoke-test/smoke.js). The script checks the version, platform, architecture and C
library, then exercises crypto, zlib, worker threads and atomics.

| Environment | Runtime | Runner or image |
| --- | --- | --- |
| Autoscan worker | `linux-x64` | The newest image in the Autoscan production registry, on `master` only |
| Minimal Ubuntu | `linux-x64` | [`ubuntu.Dockerfile`](.github/smoke-test/images/ubuntu.Dockerfile) |
| Minimal Ubuntu ARM64 | `linux-arm64` | [`ubuntu.Dockerfile`](.github/smoke-test/images/ubuntu.Dockerfile) |
| Alpine | `linux-x64-musl` | [`alpine.Dockerfile`](.github/smoke-test/images/alpine.Dockerfile) |
| Alpine ARM64 | `linux-arm64-musl` | [`alpine.Dockerfile`](.github/smoke-test/images/alpine.Dockerfile) |
| macOS x64 | `darwin-x64` | `macos-15-intel` |
| macOS ARM64 | `darwin-arm64` | `macos-26` |
| Windows Server 2022 | `win-x64` | `warp-custom-windows-2022-s` |

Each container environment is defined by a Dockerfile in [`images/`](.github/smoke-test/images), based on a
digest-pinned image that Renovate keeps up to date. Nothing is installed in the target environment, with one
exception: the musl runtimes need the C++ runtime libraries (`libstdc++` and `libgcc`), which bare Alpine does
not include, so the Alpine image adds exactly those two packages. Each job writes the runtime version, binary
checksum, runner, base image, installed package versions and result to its summary.

The Autoscan worker row follows production instead of a pinned digest. At each run,
[`resolve-autoscan-production.sh`](.github/smoke-test/resolve-autoscan-production.sh) picks the worker image
with the highest build number in the Autoscan production registry (shared-services-prod), which only holds the
`master` builds that Autoscan promotes for deployment. It pulls that image by digest with a read-only AWS role
(sonarsource-iam#2738), and warns when the image is older than 30 days. The job summary records the build
number, promotion time and image digest. A failing Autoscan row can mean that a new Autoscan deployment no
longer runs the released runtime, even when the change under test is unrelated.

The Autoscan pull role only trusts `master`, by the policy for roles in production accounts, so the Autoscan row
runs only on `master`. Pull requests, the merge queue and the `branch-*` and `dogfood-*` branches skip it. On
`master`, a runtime that does not start in the Autoscan worker image cannot be promoted or released, because
the smoke tests block promotion; it is only detected after the merge instead of before. Builds from `branch-*`
and `dogfood-*` are not tested against the Autoscan image.

The runners follow the SonarSource runner policy: `warp-custom-ubuntu-24-04` for x64 container jobs,
`github-ubuntu-24.04-arm-s` for ARM64 container jobs, `warp-custom-windows-2022-s` for Windows and GitHub-hosted
`macos-*` runners for macOS.

The matrix is defined in [`matrix.json`](.github/smoke-test/matrix.json). When adding or removing a runtime
flavor in [`runtime/pom.xml`](runtime/pom.xml), update the matrix too: the build fails if the matrix does not
test exactly the packaged runtimes.

To run a smoke test locally, extract the runtimes from a built JAR and run one flavor, optionally in one of the
container images:

```bash
mvn package
.github/smoke-test/prepare-runtimes.sh .github/smoke-test/matrix.json /tmp/runtimes
.github/smoke-test/run-smoke-test.sh /tmp/runtimes darwin-arm64
.github/smoke-test/run-smoke-test.sh /tmp/runtimes linux-arm64-musl images/alpine.Dockerfile
```

The Dynamic Languages squad owns the environment matrix.
