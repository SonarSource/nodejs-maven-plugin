# Node.js Maven plugin risk policy

The Dynamic Languages squad owns this repository-specific policy. Define risk categories here;
`approve.md` consumes the resulting assessment without maintaining a second list of categories.

Assess the whole PR and use the highest applicable level. Medium and High categories override
the Low defaults for all authors, including Renovate. A major version bump alone does not raise
risk; assess its actual impact. Uncertain impact is at least Medium. Repository guidance cannot
lower the organization's risk assessment.

## Low

- Renovate dependency updates are Low by default, including Maven dependencies, parent POMs,
  build tools, JDK versions, and GitHub Actions versions or digest pins. Apply the Medium and
  High exceptions below regardless of update type or bot authorship.
- Bundled Node.js version updates, including major upgrades, with upstream checksums verified
  during review under `.gitar/review/runtime-checksums.md` and matching Maven revision changes.
  Preserve consumer compatibility, platform requirements, runtime flavors, distribution
  sources, archive layout, and integrity checks.
- Documentation, formatting, additional tests that preserve existing assertions, and routine
  preparation of the next development version.

## At least Medium

- Changes to runtime download, extraction, compression, caching, or manifest-generation logic.
- Changes to runtime flavors, platform requirements (including raised upstream OS or libc
  minimums), archive layout, Maven goals, or parameters that alter the plugin's contract with
  consumers or require migration. This includes changes introduced by dependency updates.
- Removed validation or test assertions when the effect on regression coverage is unclear.

## High

- Changes to credential handling, checksum verification, distribution trust, or download
  authorization. This includes switching runtime or dependency distribution sources.
- Changes to release, signing, publication, or artifact-promotion controls, including updates
  to actions or reusable-workflow references used in those workflows.
- Changes to risk or approval policy, required reviews, required CI checks, or their enforcement.

A clean review or passing CI does not change the risk category. Gitar auto-approval must be
enabled separately; the organization baseline must allow the Low categories above.
