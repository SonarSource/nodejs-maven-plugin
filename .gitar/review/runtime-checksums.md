# Runtime checksum verification

For a PR that changes runtime checksums in `runtime/pom.xml`, verify every changed checksum
against the published `SHASUMS256.txt` for the exact upstream archive and Node.js version.
Derive the distribution source, version, and archive name from that file's upstream `url`,
not its Repox `proxyUrl`; do not assume every runtime uses the same distribution source.
Include the manifest URLs, archive names, and verification results in the review.

Report a checksum mismatch or an archive missing from its upstream manifest as an important
finding. If the upstream evidence cannot be retrieved or verified, state that the review is
incomplete and withhold a clean, complete verdict.

This verification applies to all runtime checksum changes, including Renovate updates.
Their Low risk classification does not waive this review requirement or approval criteria.
