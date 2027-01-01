# Contributing to hlnnt

`hlnnt` is a pure-H implementation of the Neural Network of Transformers (NNT) architecture with an optional Vulkan compute backend via `hlgpu`.

## Prerequisites

Install the **H** toolchain (`hlc`, `hlcheck`, and `hlpkg`) from [hlangdev/h-lang](https://github.com/hlangdev/h-lang). Optionally install **HV** (`hvc`) from [hlangdev/hv-lang](https://github.com/hlangdev/hv-lang) to run `make check-hv`.

GPU training and `tests/gpu_parity_test.hln` require a Vulkan 1.1+ loader and driver. On Linux, `mesa-vulkan-drivers` (lavapipe) is enough to run the GPU tests without hardware Vulkan.

## Building and testing

Run checks from the repository root:

```sh
hlpkg sync
make build
make test
make check
make check-hv
```

Run `make clean` to remove build artifacts and `.hl_cache`.

## Conventions

- Keep core library modules (`src/tasks.hln`, `src/transformer.hln`, `src/channel.hln`, `src/math_ops.hln`, `src/rng.hln`) pure H with zero `extern "C"` declarations and compatible with `make check-hv`, `--backend c`, and `--no-gc`.
- Add unit tests for new behavior and regression tests for bug fixes under `tests/`.
- Keep GPU and CPU paths numerically consistent; update `tests/gpu_parity_test.hln` when changing forward, backward, optimizer, or evaluation kernels.
- Keep `README.md` static; document user-visible changes under `## [Unreleased]` in [CHANGELOG.md](CHANGELOG.md).

## Licensing

This repository is licensed under the [BSD 3-Clause License](LICENSE). Contributions are submitted under the same BSD 3-Clause terms, and no separate contributor license agreement is required. By opening a pull request, you confirm your changes are original work (or properly attributed permissive-licensed code) that you have the right to submit under the BSD 3-Clause License.

Keep all contributions and optional dependencies strictly OSI-permissive (BSD-2-Clause, BSD-3-Clause, MIT, Apache-2.0, ISC, Zlib, or Unlicense). Do not add copyleft (GPL, LGPL, AGPL), source-available (SSPL, BSL), noncommercial, or proprietary code or dependencies.

## Pull requests

- **Signed commits required:** All pull request commits must carry a GitHub-verified commit signature (SSH or GPG).
- Keep each pull request focused on one change.
- Build and test your changes locally before opening a pull request; untested AI-generated diffs will be closed.
- Say what changed and which test commands you ran.
- Preserve existing CPU and GPU paths and CLI options unless a breaking change was agreed beforehand.
- Do not include personal names, home directory paths, email addresses, hostnames, private IP addresses, or credentials in code, tests, docs, or commit messages.
- Write concise commit messages explaining why the change was made.
- Keep discussions constructive and respectful.
