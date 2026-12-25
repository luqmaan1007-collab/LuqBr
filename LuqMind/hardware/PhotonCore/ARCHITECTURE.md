# LuqMind PhotonCore

## Design targets

- Model capacity target: 4,000,000,000,000 learned parameters
- Training target: 400,000,000,000 verified tokens
- Compute direction: photonic matrix-vector and matrix-matrix acceleration
- Conventional CPU/GPU dependency: none in the photonic compute datapath
- System status: research architecture; not fabricated, validated, or production-ready

## System architecture

PhotonCore is a proposed rack-scale photonic accelerator. It is not a single chip and it does not eliminate energy, memory, control, or data movement requirements.

### Compute plane

1. Coherent optical source bank generates wavelength-multiplexed carriers.
2. Silicon-photonic input modulators encode activation vectors.
3. Programmable Mach-Zehnder interferometer meshes perform linear transforms.
4. Wavelength-division multiplexing increases channel parallelism.
5. Balanced photodetectors convert optical outputs to electrical measurements.
6. Calibration loops compensate phase drift, thermal drift, insertion loss, and device variation.

### Memory plane

- Distributed non-volatile checkpoint storage holds model weights and optimizer state.
- Near-compute weight banks stream tiles to photonic engines.
- Versioned checkpoints are written atomically with checksums.
- Error correction and redundant copies protect stored state.
- Weight updates are applied by the training control plane and verified before activation.

### Control and training plane

A photonic matrix engine does not by itself implement a complete transformer training system. The surrounding system must perform tokenization, attention orchestration, normalization, nonlinear operations, loss calculation, gradient accumulation, optimizer updates, scheduling, and checkpoint management.

The first prototype uses a software reference implementation to validate tensor layouts and numerical behavior. Hardware control may use embedded microcontrollers, FPGA fabric, or custom ASIC control logic. Those are control components, not GPU compute engines.

## Proposed rack topology

- Optical compute trays connected through fiber backplanes
- Redundant laser and thermal-management modules
- Distributed memory shelves
- Optical switching fabric
- Independent management and safety controller
- Redundant power distribution and emergency shutdown

## Numerical requirements

Photonic arithmetic is analog and subject to noise, drift, quantization, and conversion overhead. Training requires a measured error budget for forward and backward passes. Mixed-precision training must be validated against a digital reference before scaling.

Required measurements:
- Effective MAC/s at the system boundary
- Energy per useful operation including lasers, conversion, cooling, and control
- End-to-end throughput on transformer blocks
- Forward and backward numerical error
- Calibration interval and drift
- Optical link utilization
- Checkpoint read/write throughput
- Hardware availability and fault recovery

## Scale constraints

Four trillion BF16 parameters require approximately 8 TB for raw weights alone. Training requires additional memory for gradients, optimizer state, activations, temporary buffers, redundancy, and checkpoints. The 400-billion-token target requires a verified corpus pipeline, deduplication, data governance, and auditable token accounting.

No performance, energy, cost, training-time, or production-readiness claim is made until measured on fabricated hardware.

## Development gates

1. Build a numerical simulator for a single optical linear layer.
2. Validate a small photonic mesh against a high-precision reference.
3. Characterize noise, drift, calibration, and conversion losses.
4. Demonstrate a complete transformer block with measured forward/backward error.
5. Fabricate and characterize a small silicon-photonic test chip.
6. Integrate memory, control, thermal, power, and safety subsystems.
7. Demonstrate sustained training on a small model.
8. Scale through replicated trays only after measured efficiency and reliability gates pass.
9. Independently audit model parameters, training tokens, checkpoints, and evaluation results.

## Production acceptance criteria

Production status requires:
- Fabricated and independently characterized hardware
- Verified end-to-end training and inference
- Fault tolerance and recovery tests
- Thermal, electrical, optical, and laser safety certification
- Security review and signed firmware
- Reproducible manufacturing and service procedures
- Measured capacity and performance under sustained load

Until these criteria are met, PhotonCore is a proposed engineering architecture, not a production-ready device.
