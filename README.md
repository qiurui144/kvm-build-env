# kvm-build-env

> Reproducible Docker image for building all KVM project artifacts on Linux/aarch64.
> Zero host pollution — every cross-compile, packaging, and image-gen step
> runs inside this container.

## What's included

| Tool | Version | Purpose |
|------|--------:|---------|
| `aarch64-linux-gnu-gcc` | 12 (Bookworm) | Linux + Rust C deps |
| `clang` / `clang++` | 16 | C++ host build + Rockchip BSP needs |
| `Rust` + `cargo` | 1.83 | KVM agent crates (`agents/kvm-agent-rs`, `privacy/info-privacy-rs`) |
| `Rust target` | aarch64-unknown-linux-gnu | cross-compile for RK3588 |
| `Go` | 1.24 | KVM server (`go/cmd/kvm-server`) — supports cgo cross via aarch64-linux-gnu-gcc |
| `Node` | 22 | Web frontend (`web/`) — vite/tsc |
| `cmake` / `make` / `pkg-config` | latest | C/C++ pipeline (`src/video`) |
| `RKMPP` headers + libs | vendored | Hardware H.264 encode |
| `librga` headers + libs | vendored | 2D engine |
| `RKNN` headers (toolkit2-lite) | 2.3.2 | NPU inference |
| `debhelper` + `dpkg-buildpackage` | latest | .deb packaging |
| `gh` (GitHub CLI) | latest | release artifact upload |
| `jq` / `yq` | latest | CI scripts |

## Image variants

| Tag | Size | Use case |
|-----|-----:|----------|
| `qiurui144/kvm-build-env:slim-${VER}` | ~1.2 GB | CI builds, no GUI |
| `qiurui144/kvm-build-env:${VER}` | ~2.5 GB | Includes RKNN + RKMPP + sd-fuse deps |
| `qiurui144/kvm-build-env:server-${VER}` | ~2.5 GB | server-grade variant — healthcheck + systemd journal forwarding |

## Quickstart — build any KVM-family repo

```bash
# Pull (or build locally first time)
docker pull qiurui144/kvm-build-env:latest

# From any KVM repo's root:
docker run --rm \
  -v "$PWD:/work" \
  -w /work \
  --user $(id -u):$(id -g) \
  qiurui144/kvm-build-env:latest \
  make build
```

## Build the image from this repo

```bash
docker build -t kvm-build-env:dev .
# multi-arch:
docker buildx build --platform linux/arm64,linux/amd64 -t qiurui144/kvm-build-env:dev .
```

## Versioning

Image tag tracks the **KVM main repo** version it supports:

- `qiurui144/kvm-build-env:v2.0.4` — for building KVM v2.0.4 artifacts
- `qiurui144/kvm-build-env:latest` — last GA release
- `qiurui144/kvm-build-env:edge` — master branch CI

## Why Docker (not host install)

Per the KVM derivative-repo standard `docs/specs/2026-05-25-derivative-repo-standard.md` §7:
- No `apt install gcc-aarch64-linux-gnu` polluting host
- No multi-Go-version PATH conflicts
- Reproducible builds — `docker run kvm-build-env@sha256:abc...` is byte-identical across machines
- Friendly with CI runners (GitHub Actions, GitLab CI) — single `image:` line

## Upstream

This image is based on `friendlyarm/docker-cross-compiler-novnc` for the
RK3588 toolchain layer, plus KVM-specific tools on top. The friendly-elec
base is itself derived from `friendlyarm/build-env-on-ubuntu-bionic`.

## License

Apache-2.0 — see [LICENSE](./LICENSE).
