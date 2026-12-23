# LuqBr NeuralStream

Experimental local-first AI research module inside LuqBr.

## Features
- No paid AI API and no mandatory AI hosting service.
- Original tiny character-level GRU training experiment.
- Export to ONNX at model/model.onnx.
- Chunked model download followed by ONNX Runtime Web execution.
- Public-web retrieval through Wikipedia's public search API.
- Browser-local knowledge notes.
- Integrated restricted mini terminal.
- Generated project workspace with ZIP download.

## Engineering boundary
Streaming changes how model bytes are delivered; it does not eliminate computation or memory. ONNX is a model interchange format, not a self-executing model. Inference still requires a computational device. This loader downloads chunks and assembles the bytes before creating an ONNX Runtime session; it is not zero-memory inference.

The included GRU is a research/demo model, not a ChatGPT-equivalent model. Its seed corpus is tiny. Useful multilingual conversation and coding require substantial legally usable training data, evaluation, and further model work.

## Run
Serve this folder with any static file server, then open its index page. No application backend is required. Internet access is used for browser libraries and public Wikipedia search.

## Train
Install the packages in model/requirements.txt, then run:
python model/train.py --steps 500 --output model/model.onnx

The GitHub Actions workflow builds the ONNX file and uploads it with the app as an artifact.

## Terminal commands
help, calc, search, learn, remember, code calculator, zip, status

The mini terminal is an in-app command parser, not an unrestricted operating-system shell. Generated code is not executed automatically. Internet results are untrusted data.
