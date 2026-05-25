# kvm-build-env — AI Working Instructions

Per parent KVM project ([/data/company/project/KVM/CLAUDE.md](https://github.com/qiurui144/KVM/blob/master/CLAUDE.md)) + global ~/.claude/CLAUDE.md.

## Repo scope
Docker cross-compile image for KVM (RK3588 aarch64 toolchain + RKMPP + Rust + Go + Node)

## Build environment

**MANDATORY**: All builds run inside the kvm-build-env Docker image. No host
toolchain installation. See `DEVELOP.md` for the docker run incantation.

## Branch + push policy

Per parent KVM CLAUDE.md §git push 策略:
- Default branch `main` — direct push allowed after test passes
- 分支极简: no feature branches; tags only for releases

## License + attribution

This repo: see `LICENSE` at root.
Parent KVM main repo (private) maintains its own license.
