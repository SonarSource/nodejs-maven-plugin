# Minimal Alpine. Renovate keeps the tag and digest up to date.
FROM alpine:3.25@sha256:69447917796609cfd4bc55d0e4989e311549510ca3c5ee4eb768e25dce5f78bc

# The musl runtimes need the C++ runtime libraries, which bare Alpine does not include.
# This is the same setup that the SonarQube documentation asks Alpine users to install.
RUN apk add --no-cache libstdc++ libgcc

# The smoke test only reads the mounted runtime and script, so it runs as an unprivileged user.
USER nobody
