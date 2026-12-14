# Minimal Ubuntu, as shipped. Renovate keeps the tag and digest up to date.
FROM ubuntu:26.04@sha256:a8417def3fc37c2d8cf513fe69ef871d415a45a27847779fae461c5047710edd

# The smoke test only reads the mounted runtime and script, so it runs as an unprivileged user.
USER nobody
