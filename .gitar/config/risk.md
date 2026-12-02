# Node.js Maven plugin risk policy

The Dynamic Languages squad owns this repository-specific policy. Define risk categories here;
`approve.md` consumes the resulting assessment without maintaining a second list of categories.

Assess the whole PR. For mixed changes, use the highest applicable level. The explicit Low
categories below take precedence over generic concerns about dependency versions, runtime
archives, or Maven POM files. Uncertain impact outside these categories is at least Medium.
Repository guidance cannot lower the organization's risk assessment.

## Low

- Renovate dependency updates are always Low, including major upgrades, Maven dependencies,
  parent POMs, build tools, JDK versions, and GitHub Actions versions or digest pins. An update
  to an action reference in a release workflow is still a dependency update.
- Bundled Node.js version updates, including major upgrades, with upstream checksums verified
  during review under `.gitar/review/runtime-checksums.md` and matching Maven revision changes.
  This includes OS or libc requirements inherited from the upstream Node.js release. Keep the
  existing runtime flavors, distribution sources, archive layout, and integrity checks.
- Documentation, formatting, additional tests that preserve existing assertions, and routine
  preparation of the next development version.

## At least Medium

- Changes to runtime download, extraction, compression, caching, or manifest-generation logic.
- Explicit changes to this repository's runtime flavors or platform configuration, archive
  layout, Maven goals, or parameters that alter the plugin's contract with consumers. Upstream
  platform requirements inherited solely from a Node.js version update remain Low as above.
- Removed validation or test assertions when the effect on regression coverage is unclear.

## High

- Changes to credential handling, checksum verification, distribution trust, or download
  authorization. This includes switching a runtime to a different distribution source.
- Changes to release, signing, publication, or artifact-promotion controls beyond the
  dependency reference updates classified Low above.
- Changes to risk or approval policy, required reviews, required CI checks, or their enforcement.

A clean review or passing CI does not change the risk category. Gitar auto-approval must be
enabled separately; the organization baseline must allow the Low categories above.
