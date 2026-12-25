# LuqMind PhotonCore training system

## Mission

Train LuqMind toward 4,000,000,000,000 parameters on 2,000,000,000,000 verified tokens using a photonic compute fabric. The compute datapath is optical. No CPU or GPU performs model tensor operations. This is a proposed design, not an operating machine.

## Compute architecture

### 1. Optical tensor engine

- Coherent laser bank supplies stable carriers across multiple wavelengths.
- Input modulators encode activation tiles as optical amplitudes and phases.
- Reconfigurable Mach-Zehnder interferometer meshes execute tiled linear transforms.
- Wavelength-division multiplexing carries independent channels through the same optical fabric.
- Balanced photodetectors and high-resolution converters measure outputs.
- Closed-loop calibration compensates phase drift, temperature changes, and component variation.

### 2. Nonlinear and attention engine

Transformer training also needs operations that are not a simple optical matrix multiplication. Dedicated mixed-signal ASIC blocks implement normalization, activation functions, rotary position transforms, masking, softmax reductions, loss calculation, and gradient clipping. These blocks are fixed-function/custom logic, not general-purpose CPUs or GPUs. Optical/electrical boundaries and their energy cost must be included in every benchmark.

### 3. Training update engine

A custom optimizer ASIC performs gradient accumulation and parameter updates. Distributed non-volatile memory stores weights, gradients, optimizer state, and checkpoints. Updates are versioned and committed atomically. The design must select and validate an optimizer and numeric format before any large run; the architecture does not assume that analog optical values can be stored as exact model weights.

### 4. Token data plane

- A dedicated ingest appliance validates source manifests, licenses, and dataset hashes.
- A deterministic tokenizer service emits token IDs and signed shard manifests.
- Optical encoders map token/activation streams into modulator inputs.
- A token-accounting controller records only tokens that completed the defined training step and were included in a committed checkpoint.
- Duplicate, rejected, padded, replayed, and failed tokens are excluded from the verified-token total.
- Each training epoch records dataset hash, tokenizer version, shard ID, token count, checkpoint hash, and validation status.

The ingest and tokenizer controllers are not model-compute engines. The full system still consumes physical power and requires memory, cooling, networking, and maintenance.

## 4T model capacity

The target configuration is a design target only. Four trillion BF16 weights alone occupy approximately 8 TB. Training additionally needs activations, gradients, optimizer state, communication buffers, redundancy, and checkpoints. The memory system must be sized from a validated optimizer and parallelism plan rather than from weight size alone.

## 2T verified-token plan

The target is 2,000,000,000,000 unique, accepted training-token presentations under a published counting policy. A token is not counted merely because it was downloaded, tokenized, queued, or sent to a device. It is counted only after a successful training step and durable checkpoint/ledger commit.

The ledger must support:
- immutable dataset and tokenizer identities
- per-shard token counts and deduplication evidence
- completed-step records
- checkpoint SHA-256 and model configuration hash
- rejected/failed/replayed token accounting
- independent audit and reproducible totals

## Training sequence

1. Fabricate and electrically/optically characterize a small photonic mesh.
2. Validate matrix operations against a high-precision reference.
3. Build the nonlinear, attention, optimizer, and memory ASIC blocks.
4. Train a small transformer end-to-end on the integrated system.
5. Measure loss curves, convergence, numerical error, throughput, and energy at the wall.
6. Run reliability tests and verify checkpoint recovery.
7. Scale the fabric in replicated optical trays.
8. Start the large run only after capacity, thermal, power, and data-pipeline gates pass.
9. Publish signed checkpoint manifests and an independently audited token ledger throughout training.

## Hard acceptance gates

A run may claim training progress only when hardware telemetry, committed checkpoints, and token ledger entries agree. A target is achieved only when the final checkpoint is independently verified to contain the configured parameter count and the ledger proves 2T eligible tokens were processed.

## Current status

- Physical photonic hardware fabricated: no
- Optical training run completed: no
- 4T trained checkpoint: no
- 2T verified tokens processed: no
- Production readiness: no

The repository contains a design and software-side verification approach. It cannot fabricate the device or run the training job by itself.
