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
- Synchronous multi-pass execution with unit-RMS per-pass rescaling, the zero-state guard for inactive cells, and shared, separate, or per-layer block tying (`src/nnt.hln`).
- Time-stepped recurrence mode with per-cell learned initial memories and projection matrices for parity (`src/nnt.hln`).
- Analytical backward pass through all passes and token steps, paired with AdamW and global L2 gradient norm clipping (`src/optim.hln`).
- Synthetic task generators and bit / whole-sequence accuracy metrics for sorting, binary addition, list reversal, and parity (`src/tasks.hln`).
- Self-contained `@[nogc]` math and PRNG modules (`src/math_ops.hln`, `src/rng.hln`) with no `extern "C"` declarations in the repository.

## Limits and differences from the paper

- Runs on CPU in `F32` only (no GPU backend or batched matrix kernel yet).
- Open gates are fixed at 1 without allocating unused gate placeholder parameters, so the 8 x 8 shared-block sorting preset holds 50,384 active parameters rather than the paper's 56,628 parameter count (which retains gate placeholders).
- Hard-concrete learned gates, same-position attention channels, cross-attention channels, and single-pass OpenWebText language modeling are not implemented here.
- Dropout is not wired into the block yet.

## Build and test

Requires the [H toolchain](https://github.com/hlangdev/h-lang) (`hlc`). Optional strict policy checking works with [HV](https://github.com/hlangdev/hv-lang) (`hvc`).

```sh
make build
make test
make check
make check-hv
```

The core library modules build cleanly under both the default LLVM backend, `--backend c`, and `--no-gc`.

## CLI usage

Inspect a preset configuration and parameter breakdown:

```sh
./build/hlnnt info --task sorting
./build/hlnnt info --task parity
```

Run a small CPU training session and evaluate on held-out lengths:

```sh
./build/hlnnt train --task addition --layers 2 --width 2 --dim 8 --passes 3 --steps 40 --seed 42
```

Run `./build/hlnnt --help` for the full option list.

## License

BSD 3-Clause. See [LICENSE](LICENSE).
