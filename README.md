# hlnnt

[![License: BSD-3-Clause](https://img.shields.io/badge/License-BSD_3--Clause-green.svg)](LICENSE)

A from-scratch implementation of the **Neural Network of Transformers (NNT)** architecture written in [H](https://github.com/hlangdev/h-lang), licensed under the BSD 3-Clause License.

## Paper

This repository implements the core architecture and synthetic benchmarks from:

- **Title:** *Neural Network of Transformers*
- **Authors:** Abderrahmene Hamdi and Ryohei Sasano (Graduate School of Informatics, Nagoya University)
- **Date:** December 24, 2026
- **Link:** [https://www.alphaxiv.org/abs/2612.nnt](https://www.alphaxiv.org/abs/2612.nnt)

## What is implemented

An NNT arranges Transformer cells in an `L x W` grid. Each cell keeps a state tensor over the sequence. On each synchronous pass, a cell assembles its input from its own previous state, the cell directly below it, messages from other cells through a static linear channel, and the embedded input (injected at the bottom layer every pass). It applies a bias-free pre-norm Transformer block and rescales each token state to unit root mean square. After the final pass, the top-layer states are averaged, passed through RMSNorm, and projected by the output head.

The code covers:

- Bias-free pre-norm Transformer block (`src/transformer.hln`): RMSNorm, causal multi-head self-attention with RoPE (base 10,000), and a `4 * d` GELU MLP.
- Communication-subspace channel (`src/channel.hln`): learned scalar copies across all ordered pairs plus rank-`r` corrections (`V_ji`, `U_ji`, with `U_ji` zero-initialized) between cells in the same or adjacent layers, plus a no-channel mode.
- Synchronous multi-pass execution with unit-RMS per-pass rescaling, the zero-state guard for inactive cells, per-cell dropout, learned input bias, and shared, separate, or per-layer block tying (`src/nnt.hln`).
- Looped Transformer baselines (`src/looped.hln`): `LT-12` (12 blocks, `d=40`, 9-12 passes), `LS-18` (14-18 passes), and parameter-matched configs.
- Time-stepped recurrence mode with per-cell learned initial memories and projection matrices for parity (`src/nnt.hln`).
- Analytical backward pass through all passes and token steps, paired with AdamW and global L2 gradient norm clipping (`src/optim.hln`).
- Vulkan compute backend via `hlgpu` (`src/gpu_kernels.hln`, `src/gpu_train.hln`) for batched training and evaluation, with CPU fallback.
- Length-generalization comparison command (`hlnnt compare`) with best-development checkpoint selection and SVG/CSV output (`src/showcase.hln`).
- Synthetic task generators and bit / whole-sequence accuracy metrics for sorting, binary addition, list reversal, and parity (`src/tasks.hln`).
- Self-contained `@[nogc]` math and PRNG modules (`src/math_ops.hln`, `src/rng.hln`).

## Limits and differences from the paper

- Open gates are fixed at 1 without allocating unused gate placeholder parameters, so the 8 x 8 shared-block sorting preset holds 50,400 active parameters rather than the paper's 56,628 (which retains unused gate placeholders).
- Hard-concrete learned gates, same-position attention channels, cross-attention channels, and OpenWebText language modeling are not implemented here.
- Per-cell dropout runs on the GPU path (`--dropout 0.1`); the CPU reference path runs with `dropout = 0`.
- Time-stepped parity runs on CPU; sorting, binary addition, and list reversal run on both GPU and CPU.

## Install

Linux, FreeBSD, and macOS:

```sh
curl -fsSL https://raw.githubusercontent.com/hlangdev/hlnnt/main/scripts/install.sh | sh
```

Windows (PowerShell):

```powershell
irm https://raw.githubusercontent.com/hlangdev/hlnnt/main/scripts/install.ps1 | iex
```

Both scripts fetch a checksum-verified release archive when available for your platform, or build from source if `hlc` is installed.

## Build and test

Building from source requires the [H toolchain](https://github.com/hlangdev/h-lang) (`hlc` and `hlpkg`). Optional strict policy checking works with [HV](https://github.com/hlangdev/hv-lang) (`hvc`).

```sh
hlpkg sync
make build
make test
make check
make check-hv
```

The core library modules build cleanly under both the default LLVM backend, `--backend c`, and `--no-gc`.

## CLI usage

Check detected Vulkan devices or print a preset configuration:

```sh
hlnnt gpu
hlnnt info --task sorting
hlnnt info --task parity
```

Compare shared-block NNT against `LT-12` on sorting:

```sh
hlnnt compare --task sorting --device auto --steps 10000 --batch 64 --lr 0.001 --wd 0.0001 --dropout 0.1 --dev-every 500 --eval-episodes 832 --svg sorting.svg --csv sorting.csv
```

Run a small CPU training session:

```sh
hlnnt train --task addition --device cpu --layers 2 --width 2 --dim 8 --passes 3 --steps 40 --seed 42
```

Run `hlnnt --help` for the full option list.

## License

BSD 3-Clause. See [LICENSE](LICENSE).
