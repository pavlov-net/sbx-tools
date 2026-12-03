# syntax=docker/dockerfile:1@sha256:572cebbc2b15e6f84c077742952674889cb63cd5e9b80abdffcbe587b6f19183
# Content recipe for the sfw mixin (descriptor: sfw.yaml).
FROM docker.io/library/debian:trixie-slim@sha256:8aa5a7bf5a1955bddbe7d74fcdd0b91ab30e74362a8b73af672b0481b35b44a0 AS build
RUN apt-get update \
 && apt-get install -y --no-install-recommends ca-certificates curl \
 && rm -rf /var/lib/apt/lists/*

ARG TARGETARCH
# renovate: datasource=github-releases depName=SocketDev/sfw-free
ARG SFW_VERSION=1.16.1
ARG SFW_SHA256_AMD64=302353af088475ef0aa85afaffe67ef42bd564c437208c92c6a753bc3c4c901d
ARG SFW_SHA256_ARM64=2e49fcb3246093983bb3468abf392d74f6883de6c40658842d84f4ffc8d42a4e

RUN <<EOF
#!/usr/bin/env bash
set -euo pipefail
case "$TARGETARCH" in
  amd64) SFW_A=x86_64; SFW_SHA256="$SFW_SHA256_AMD64" ;;
  arm64) SFW_A=arm64;  SFW_SHA256="$SFW_SHA256_ARM64" ;;
  *) echo "unsupported TARGETARCH: $TARGETARCH" >&2; exit 1 ;;
esac
curl -fsSL "https://github.com/SocketDev/sfw-free/releases/download/v${SFW_VERSION}/sfw-free-linux-${SFW_A}" -o /tmp/sfw
echo "${SFW_SHA256}  /tmp/sfw" | sha256sum -c -
install -D -m 0755 /tmp/sfw /out/opt/socket/bin/sfw

# Shims for the workload's package managers (sfw.yaml requires them).
# /usr/local/bin precedes /usr/bin on the workload PATH; a mixin can't prepend
# a directory of its own. npm, bun and cargo wrap themselves in their own
# mixins.
mkdir -p /out/usr/local/bin
for cmd in uv uvx; do
  printf '#!/bin/sh\nexec /opt/socket/bin/sfw /usr/bin/%s "$@"\n' "$cmd" > "/out/usr/local/bin/$cmd"
  chmod 0755 "/out/usr/local/bin/$cmd"
done
# pip goes through uv's pip-compatible interface.
for cmd in pip pip3; do
  printf '#!/bin/sh\nexec /opt/socket/bin/sfw /usr/bin/uv pip "$@"\n' > "/out/usr/local/bin/$cmd"
  chmod 0755 "/out/usr/local/bin/$cmd"
done
EOF

FROM scratch
COPY --from=build --chown=0:0 /out /
