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
