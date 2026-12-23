#!/usr/bin/env bash
# Usage: ./run.sh            local only
#        ./run.sh --public   also opens a public URL (needs cloudflared)
set -euo pipefail
REPO=luqmaan1007-collab/LuqBr BRANCH=appsmith-ai
HERE="$(cd "$(dirname "$0")" && pwd)"; WORK="$HERE/../luqbr-work"
for c in gh git python3 node; do command -v $c >/dev/null || { echo "Please install $c"; exit 1; }; done
gh auth status >/dev/null || gh auth login -s repo,workflow
gh auth setup-git
[ -d "$WORK" ] || gh repo clone "$REPO" "$WORK"
cd "$WORK"; git fetch origin
if git rev-parse -q --verify "origin/$BRANCH" >/dev/null; then git checkout -B $BRANCH "origin/$BRANCH"; else git checkout -b $BRANCH; fi
cp -R "$HERE"/. .
git add agent.py live.py mcp_server.py run.sh requirements.txt README.md .gitignore static train .github
git diff --cached --quiet || git commit -m "Add AppSmith"
git push -u origin $BRANCH

echo "Waiting for training..."
RUN=""
for i in $(seq 30); do
  RUN=$(gh run list -R $REPO -w train.yml -b $BRANCH -L 1 --json databaseId -q '.[0].databaseId' 2>/dev/null || true)
  [ -n "$RUN" ] && break; sleep 10
done
[ -n "$RUN" ] || { echo "No training run. Check the Actions tab."; exit 1; }
gh run watch "$RUN" -R $REPO --exit-status
rm -f model.pt; gh run download "$RUN" -R $REPO -n model

python3 -m venv .venv; . .venv/bin/activate
pip install -q -r requirements.txt torch
export GITHUB_REPO=$REPO GITHUB_TOKEN="$(gh auth token)" MODEL_URL=http://127.0.0.1:8080/v1
python train/model.py serve & M=$!
trap 'kill $M ${T:-} 2>/dev/null || true' EXIT
if [ "${1:-}" = "--public" ]; then cloudflared tunnel --url http://127.0.0.1:8000 & T=$!; fi
uvicorn live:app --host 127.0.0.1 --port 8000
