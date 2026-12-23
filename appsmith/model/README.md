# AppSmith model pipeline (stage 1)

## Baseline model

Start from `Qwen/Qwen2.5-Coder-7B-Instruct`. Its published model card declares Apache-2.0. Keep the upstream model card and licence with every derived checkpoint. This is a practical baseline, not a claim that it already reaches the Terminal-Bench target.

- Upstream: https://huggingface.co/Qwen/Qwen2.5-Coder-7B-Instruct
- Licence: Apache-2.0 (verify the exact revision before each run).
- Fine-tuning method planned: QLoRA / PEFT + TRL SFT.
- Export planned: merge adapter, then llama.cpp GGUF conversion and quantization.
- Languages: web (HTML/CSS/JavaScript/TypeScript), Kotlin/Android, Swift/iOS, Luau/Roblox and Rojo project configuration.

## Hardware and cost planning

A 7B QLoRA run should be planned around one 80 GB NVIDIA A100 or a comparable supported GPU. Use a larger multi-GPU setup only if profiling shows it is needed. A realistic first experiment is 1–4 days including dataset preparation, training, validation and export; this is a planning range, not a measured runtime.

Cloud GPU rental prices vary substantially by provider, region, availability and storage. Budget roughly USD 100–500 for an initial controlled experiment, then stop and inspect logs before authorizing larger runs. GitHub-hosted standard runners are CPU runners: the training workflow therefore requires a self-hosted GPU runner labelled `self-hosted,linux,x64,gpu`. Never silently fall back to CPU training.

## Dataset policy

Only use code with a recorded, reviewed permissive SPDX licence. The current allowlist in `validate_manifest.py` is Apache-2.0, MIT, BSD-2-Clause, BSD-3-Clause, ISC, 0BSD and Unlicense. Add licences only after legal review.

Each JSONL manifest row must identify:
- repository and immutable commit SHA;
- repository-relative source path and language;
- SPDX licence and a licence-evidence URL;
- raw source URL pinned to that commit;
- SHA-256 of the downloaded source.

Missing licence metadata, mutable branch URLs, unknown licences, unsupported extensions, oversized files and Terminal-Bench task material are rejected. A public repository is not automatically licensed for reuse. Keep upstream notices and the manifest with the resulting dataset/model. Never include private, leaked, credential-bearing, or unlicensed code.

Create the manifest yourself from reviewed repositories; do not scrape arbitrary GitHub search results. The validator is a provenance gate, not a legal determination that a repository's licence is valid or covers every file.

## Stage 1 test

Run:

```bash
python -m unittest discover -s appsmith/model -p 'test_*.py' -v
python appsmith/model/validate_manifest.py --manifest appsmith/model/manifest.jsonl
```

An empty manifest is valid and produces zero approved records. This is intentional: no unreviewed code is silently added.

## Planned next stages

1. Dataset acquisition and review (this stage establishes the provenance gate).
2. QLoRA training and held-out non-benchmark validation.
3. Merge, GGUF export and inference smoke test.
4. Official Terminal-Bench run with a pinned release, harness, agent settings and raw logs.
5. Mobile PWA, authenticated backend, sandboxed build agent, MCP tools and platform build workflows.

Do not train on Terminal-Bench tasks, solutions, hidden tests or benchmark-derived synthetic examples. Freeze training data before evaluation.
