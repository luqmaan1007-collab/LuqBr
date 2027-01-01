# LuqMind

LuqMind is an experimental, browser-first general research assistant prototype.

## What it does
- Runs as a static website on GitHub Pages.
- Searches Wikipedia's public search API when a question is submitted.
- Retrieves article summaries, ranks them by query-term overlap, and streams the result in visible text chunks.
- Links the source pages so answers can be checked.
- Requires no application server, API key, hosted model, or account.

## Important distinction
LuqMind is **not** a frontier large language model, trained general intelligence, or a top-three AI system. The current prototype does not train neural-network weights. It performs live retrieval and extractive synthesis from public sources. The visible streaming is UI chunking, not model-token generation. Browser execution still uses the visitor's device and network; zero computation is not technically possible.

## Deploy
1. In GitHub, open repository Settings → Pages.
2. Select **GitHub Actions** as the build and deployment source.
3. Pushes to this branch deploy the site automatically through the included workflow.
4. The site URL will be shown in Settings → Pages after the first successful deployment.

## Local preview
Open `index.html` in a modern browser. Internet access is required for live research.

## Next research milestones
A real general-purpose language model requires a trained model, evaluation data, substantial compute, and a reliable inference runtime. A browser-only static page cannot provide those capabilities by itself.