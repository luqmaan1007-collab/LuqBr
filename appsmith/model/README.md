# AppSmith model pipeline

## CPU-first baseline

The no-rental path uses **Qwen/Qwen2.5-Coder-0.5B-Instruct**, an instruction-tuned 0.49B-parameter coding model. Its Hugging Face model card declares Apache-2.0. The model weights are approximately 988 MB.

- Model: https://huggingface.co/Qwen/Qwen2.5-Coder-0.5B-Instruct
- Pinned model revision: \`ea99d3edbfc6669b8b24cbaa6a98ec0e857f0155\`
- Fine-tuning: CPU-only LoRA through Transformers and PEFT.
- Runner: \`ubuntu-24.04\` GitHub-hosted runner; no GPU labels or rental.
- Training examples: \`seed_train.jsonl\`, authored for AppSmith and dedicated to CC0-1.0.
- Output: LoRA adapter and JSON report uploaded as a GitHub Actions artifact for 7 days.

The public GitHub-hosted Linux runner documentation currently lists 4 CPUs and 16 GB RAM for \`ubuntu-24.04\`. CPU training is slower than GPU training; this experiment limits itself to one epoch, batch size 1, gradient accumulation 2, sequence length 384 and LoRA rank 8.

## Important limits

This is a starter experiment, not foundation-model training. It adapts an existing model using a small, project-authored dataset. It will not create a frontier-level coding model by itself. The 70% Terminal-Bench score remains an unverified target. Do not claim it until a pinned, independent evaluation has completed and raw logs are available.

No benchmark task, hidden test, benchmark solution, private code, or unreviewed third-party repository is included in the starter dataset. External code may only be added after licence and provenance review using the separate manifest gate.

## Run

The workflow starts on changes to the training script, dataset or workflow, and can also be started manually from the Actions tab. The preflight job validates data without downloading model weights. The training job downloads the pinned model revision, performs CPU LoRA fine-tuning, and uploads the adapter and report. No Hugging Face token is required because the selected model is public.

## Stage status

- Stage 1: provenance validator and tests — passed.
- CPU baseline selection — model card and revision recorded.
- CPU training implementation — added; execution result must be checked in Actions.
- Terminal-Bench — not run; score not established.
- GGUF export, agent runtime, PWA, MCP and platform build workflows — not yet implemented.

## Original model licence

The upstream model is distributed under Apache-2.0 as declared by its model card. Preserve upstream licence and notices with any redistributed model or adapter. The AppSmith-authored starter examples are dedicated to CC0-1.0; they contain no copied third-party source files.
