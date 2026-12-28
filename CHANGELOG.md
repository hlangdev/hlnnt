# Changelog

## [Unreleased]

- Initial H implementation of Neural Network of Transformers (Hamdi and Sasano, 2026).
- Bias-free pre-norm Transformer block with RMSNorm, causal self-attention, RoPE (base 10,000), and GELU MLP.
- Synchronous layered grid with Equation (1) state assembly, parameter-free unit-RMS rescaling, zero-state guard, and top-layer mean readout.
- Equation (2) communication-subspace channel with learned scalar copies and rank-r corrections between same-layer and adjacent-layer cells, plus no-channel mode.
- Shared-block, separate-block, and per-layer block sharing modes.
- Time-stepped recurrence mode with per-cell learned memory projections for parity.
- Analytical backward pass (BPTT through passes) and AdamW optimizer with global L2 gradient clipping.
- Task generators and evaluation metrics for sorting, binary addition, list reversal, and parity.
- Pure-H math and PRNG modules with zero `extern "C"` declarations.
- Finite-difference gradient checks and end-to-end training smoke tests.
- Paper-faithful Looped Transformer baseline (`src/looped.hln`) with full BPTT backward pass and presets matching Hamdi & Sasano (2026): `LT-12` (12 stacked bias-free blocks, `d=40`, `heads=4`, `ffn=160`, `P=9..12` train / `12` test, ~231.8K params), `LS-18` (`P=14..18`), `LT-12-small` (`d=20`), parameter-matched, and wide variants.
- Learned `in_proj` bias across NNT, Looped Transformer, and GPU kernels (matching `nn.Linear(in_dim, d, bias=True)` so zero-valued input tokens do not collapse to zero embeddings).
- Pure-H Vulkan 1.1+ GPU training and evaluation backend (`src/gpu_kernels.hln`, `src/gpu_train.hln`) via `hlgpu` (`35` SPIR-V 1.3 compute kernels including 16x16 LDS-tiled GEMM/channel kernels, 256-lane deterministic reductions with zero atomics, stateless PCG32 per-cell dropout, static pre-bound descriptor sets, single-submit command buffers, and 1-pass-slot ping-pong OOD evaluation).
- Head-to-head `hlnnt compare` CLI (`--device auto|gpu|cpu`, `--dropout`, `--lt-preset`, `--dev-every`, `--eval-lens`, `--eval-episodes`, `--svg`, `--csv`) with best-development checkpoint selection, `hlnnt gpu` device listing, and pure-H 16:9 dark-mode SVG + CSV showcase generator (`src/showcase.hln`).
- GPU kernel SPIR-V verification (`tests/gpu_kernels_test.hln`) and live GPU-vs-CPU numerical parity tests (`tests/gpu_parity_test.hln`, `7,213` checks across forward, BPTT gradients, AdamW steps, and OOD evaluation).
- Verified sorting length-generalization showcase (`assets/showcase_sorting.svg`, `.png`, `.csv`) on Linux `x86_64` (`hlc 0.5.3`, AMD Radeon RX 7900 XT / RADV NAVI31, `10,000` steps, `batch=64`, `lr=1e-3`, `wd=1e-4`, `dropout=0.1`, `N=4..16` train, `P=9..12` train / `12` test, best-dev checkpoint, `832` test episodes/length, single seed `42` — note paper runs `39,000` steps across 10 seeds): shared-block NNT (`50,400` params, `85.81 ms/step`) reached `97.7%` bit / `81.6%` exact-seq at `N=16` and `90.2%` bit / `42.4%` exact-seq at `N=50` (OOD), versus `LT-12` (`231,840` params, `86.09 ms/step`) at `91.5%` bit / `43.0%` exact-seq (`N=16`) and `65.4%` bit / `0.7%` exact-seq (`N=50`).
- Cross-platform install scripts (`scripts/install.sh` for Linux/FreeBSD/macOS with SHA-256 verification and source-build fallback; `scripts/install.ps1` for Windows PowerShell with zip-slip and SHA-256 checks) and 5-target GitHub Actions release workflow (`.github/workflows/release.yml` for Linux `x86_64`/`aarch64`, macOS `arm64`, FreeBSD `x86_64`, and Windows `x86_64`).
