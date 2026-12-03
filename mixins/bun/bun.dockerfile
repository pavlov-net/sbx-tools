# syntax=docker/dockerfile:1@sha256:572cebbc2b15e6f84c077742952674889cb63cd5e9b80abdffcbe587b6f19183
# Content recipe for the bun mixin (descriptor: bun.yaml).
FROM docker.io/library/debian:trixie-slim@sha256:8aa5a7bf5a1955bddbe7d74fcdd0b91ab30e74362a8b73af672b0481b35b44a0 AS build
RUN apt-get update \
 && apt-get install -y --no-install-recommends ca-certificates curl unzip \
 && rm -rf /var/lib/apt/lists/*

ARG TARGETARCH
# renovate: datasource=npm depName=bun
ARG BUN_VERSION=1.4.5
ARG BUN_SHA256_AMD64=94559b3b528995a49452f9f2404cec74f2efd7d06e0a000a8cd214b02c3666eb
ARG BUN_SHA256_ARM64=18656a3bf0ea5641f5796ae4213b75255579a70a0fded2f337933785568cdf84

RUN <<EOF
#!/usr/bin/env bash
set -euo pipefail
case "$TARGETARCH" in
  amd64) BUN_A=x64;     BUN_SHA256="$BUN_SHA256_AMD64" ;;
  arm64) BUN_A=aarch64; BUN_SHA256="$BUN_SHA256_ARM64" ;;
  *) echo "unsupported TARGETARCH: $TARGETARCH" >&2; exit 1 ;;
esac
curl -fsSL "https://github.com/oven-sh/bun/releases/download/bun-v${BUN_VERSION}/bun-linux-${BUN_A}.zip" -o /tmp/bun.zip
echo "${BUN_SHA256}  /tmp/bun.zip" | sha256sum -c -
mkdir -p /out/opt/bun/bin
unzip -q -j /tmp/bun.zip "bun-linux-${BUN_A}/bun" -d /out/opt/bun/bin
EOF

FROM scratch
COPY --from=build --chown=0:0 /out /

# Entry points: through Socket Firewall when the sfw mixin is present.
COPY --chmod=0755 <<'EOF' /usr/local/bin/bun
#!/bin/sh
[ -x /opt/socket/bin/sfw ] && exec /opt/socket/bin/sfw /opt/bun/bin/bun "$@"
exec /opt/bun/bin/bun "$@"
EOF
COPY --chmod=0755 <<'EOF' /usr/local/bin/bunx
#!/bin/sh
exec /usr/local/bin/bun x "$@"
EOF

# Appended to the workload's PATH: where `bun install -g` puts executables.
ENV PATH=/home/agent/.bun/bin
