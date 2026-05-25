# KVM build environment — RK3588 cross-compile + Rust + Go + Node toolchains.
# Per docs/specs/2026-05-25-derivative-repo-standard.md §7: zero host pollution
# is the entire point of this image.

FROM debian:bookworm

ARG DEBIAN_FRONTEND=noninteractive

# Toolchains layer (most stable; least likely to change)
RUN apt-get update && apt-get install -y --no-install-recommends \
    # cross-compile core
    gcc-aarch64-linux-gnu g++-aarch64-linux-gnu \
    gcc-riscv64-linux-gnu g++-riscv64-linux-gnu \
    libc6-dev-arm64-cross libc6-dev-riscv64-cross \
    # native build essentials
    build-essential \
    cmake make pkg-config \
    clang lld llvm \
    # kernel build deps (per docs/RK3588_KERNEL_AUDIT.md §1 — without these
    # `make Image dtbs` fails at first config / version-string / BTF step)
    bc flex bison libssl-dev libelf-dev dwarves \
    # debian packaging
    debhelper dpkg-dev fakeroot \
    # version control + GitHub
    git curl ca-certificates \
    # scripting + JSON / YAML
    bash python3 python3-pip jq \
    # archive tools (sd-fuse needs xz/zst)
    xz-utils zstd cpio kmod \
    # net deps
    wget gnupg2 \
    && apt-get clean && rm -rf /var/lib/apt/lists/*

# yq via pip (network-stable; avoids GitHub release flakiness)
# python3-yq provides yq as a Python wrapper around jq+xq
RUN pip3 install --no-cache-dir --break-system-packages yq

# GitHub CLI (best-effort; skip on network failure to keep build resilient)
RUN curl -fsSL --max-time 60 --retry 3 \
    https://cli.github.com/packages/githubcli-archive-keyring.gpg \
    | gpg --dearmor -o /usr/share/keyrings/githubcli-archive-keyring.gpg \
    && echo "deb [arch=amd64 signed-by=/usr/share/keyrings/githubcli-archive-keyring.gpg] https://cli.github.com/packages stable main" \
    > /etc/apt/sources.list.d/github-cli.list \
    && apt-get update && apt-get install -y --no-install-recommends gh \
    && apt-get clean && rm -rf /var/lib/apt/lists/* \
    || echo "WARN: gh CLI install failed (offline?); image still functional without it"

# Go 1.24 (pinned). Download to tmp then extract — separates network
# from extraction so curl --retry can recover from broken transfers.
# Mirror fallback: go.dev → mirrors.aliyun.com for CN-hosted CI runners.
ENV GO_VERSION=1.24.0
RUN set -eux; \
    for URL in \
        "https://go.dev/dl/go${GO_VERSION}.linux-amd64.tar.gz" \
        "https://mirrors.aliyun.com/golang/go${GO_VERSION}.linux-amd64.tar.gz" \
        "https://gomirrors.org/dl/go/go${GO_VERSION}.linux-amd64.tar.gz" ; do \
        if curl -fsSL --retry 5 --retry-delay 5 --max-time 300 -o /tmp/go.tar.gz "$URL"; then \
            echo "got Go from $URL"; break; \
        fi; \
    done; \
    test -s /tmp/go.tar.gz; \
    tar -C /usr/local -xzf /tmp/go.tar.gz; \
    rm /tmp/go.tar.gz
ENV PATH="/usr/local/go/bin:${PATH}"
ENV GOPATH=/go
ENV GOCACHE=/go/cache
RUN mkdir -p ${GOPATH} ${GOCACHE} && chmod -R 0777 ${GOPATH}

# Rust 1.83 + aarch64 target (pinned)
ENV RUST_VERSION=1.83.0
RUN curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs \
    | sh -s -- -y --default-toolchain ${RUST_VERSION} --profile minimal \
    --target aarch64-unknown-linux-gnu
ENV PATH="/root/.cargo/bin:${PATH}"
ENV CARGO_HOME=/root/.cargo
ENV RUSTUP_HOME=/root/.rustup
ENV CARGO_TARGET_AARCH64_UNKNOWN_LINUX_GNU_LINKER=aarch64-linux-gnu-gcc

# Node 22 (pinned). Same retry+mirror pattern as Go above.
ENV NODE_VERSION=22.13.1
RUN set -eux; \
    for URL in \
        "https://nodejs.org/dist/v${NODE_VERSION}/node-v${NODE_VERSION}-linux-x64.tar.xz" \
        "https://mirrors.aliyun.com/nodejs-release/v${NODE_VERSION}/node-v${NODE_VERSION}-linux-x64.tar.xz" \
        "https://npmmirror.com/mirrors/node/v${NODE_VERSION}/node-v${NODE_VERSION}-linux-x64.tar.xz" ; do \
        if curl -fsSL --retry 5 --retry-delay 5 --max-time 300 -o /tmp/node.tar.xz "$URL"; then \
            echo "got Node from $URL"; break; \
        fi; \
    done; \
    test -s /tmp/node.tar.xz; \
    tar -xJ -C /usr/local --strip-components=1 -f /tmp/node.tar.xz; \
    rm /tmp/node.tar.xz; \
    node --version && npm --version

# Cross-arch sysroot for cargo aarch64 link
ENV PKG_CONFIG_PATH=/usr/lib/aarch64-linux-gnu/pkgconfig
ENV PKG_CONFIG_ALLOW_CROSS=1

# Workdir convention — KVM repos mount their source at /work
WORKDIR /work

# Default cmd — show versions so `docker run kvm-build-env` is self-describing
CMD ["bash", "-lc", "\
    echo '=== kvm-build-env tool versions ==='; \
    gcc --version | head -1; \
    aarch64-linux-gnu-gcc --version | head -1; \
    clang --version | head -1; \
    go version; \
    rustc --version; \
    cargo --version; \
    node --version; \
    npm --version; \
    cmake --version | head -1; \
    gh --version | head -1; \
    echo '=== mount source at /work and run your build ==='\
"]

# Healthcheck — verify all tools resolve
HEALTHCHECK --interval=30s --timeout=10s --start-period=5s --retries=3 \
    CMD which gcc aarch64-linux-gnu-gcc go cargo node gh >/dev/null || exit 1

LABEL org.opencontainers.image.source="https://github.com/qiurui144/kvm-build-env"
LABEL org.opencontainers.image.licenses="Apache-2.0"
LABEL org.opencontainers.image.description="Reproducible Docker image for building all KVM project artifacts (RK3588 cross-compile + Rust + Go + Node)"
LABEL org.opencontainers.image.vendor="qiurui144"
