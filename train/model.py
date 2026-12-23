"""Own tiny byte-level GPT, trained from scratch. `train` or `serve`."""
import random, sys, torch, torch.nn as nn, torch.nn.functional as F
CTX = 768

class GPT(nn.Module):
    def __init__(s, d=192):
        super().__init__()
        s.tok, s.pos = nn.Embedding(256, d), nn.Embedding(CTX, d)
        layer = nn.TransformerEncoderLayer(d, 6, d*4, 0.0, "gelu", batch_first=True, norm_first=True)
        s.body, s.out = nn.TransformerEncoder(layer, 4), nn.Linear(d, 256)
    def forward(s, x):
        m = nn.Transformer.generate_square_subsequent_mask(x.size(1))
        h = s.tok(x) + s.pos(torch.arange(x.size(1)))
        return s.out(s.body(h, mask=m, is_causal=True))

def example():
    name = random.choice(["counter", "clicker", "todo list", "dice roller"])
    color = random.choice(["red", "blue", "green", "purple", "orange", "black"])
    if name == "todo list":
        ui = '<input id="i"><button id="b">Add</button><ul id="l"></ul>'
        js = 'b.onclick=()=>{const x=document.createElement("li");x.textContent=i.value;l.append(x);i.value=""}'
    elif name == "dice roller":
        ui = '<h2 id="o">-</h2><button id="b">Roll</button>'
        js = 'b.onclick=()=>o.textContent=1+Math.floor(Math.random()*6)'
    else:
        ui = '<h2 id="o">0</h2><button id="b">+1</button>'
        js = 'let n=0;b.onclick=()=>o.textContent=++n'
    return (f"make a {color} {name}\x01=== FILE: www/index.html ===\n<!doctype html>\n<h1 style=\"color:{color}\">{name}</h1>\n"
            f"{ui}\n<script>{js}</script>\n=== END ===\x00")

def train(steps=3000):
    net = GPT(); opt = torch.optim.AdamW(net.parameters(), 1e-3)
    for step in range(steps):
        rows = [list(example().encode())[:CTX] for _ in range(24)]
        n = max(map(len, rows))
        x = torch.tensor([r + [0]*(n-len(r)) for r in rows])
        y = x[:, 1:].clone()
        for i, r in enumerate(rows): y[i, len(r)-1:] = -100
        loss = F.cross_entropy(net(x[:, :-1]).flatten(0, 1), y.flatten(), ignore_index=-100)
        opt.zero_grad(); loss.backward(); opt.step()
        if step % 100 == 0: print(step, loss.item(), flush=True)
    torch.save(net.state_dict(), "model.pt")

def serve():
    from fastapi import FastAPI
    import uvicorn
    net = GPT(); net.load_state_dict(torch.load("model.pt", map_location="cpu")); net.eval()
    app = FastAPI()
    @app.post("/v1/chat/completions")
    def chat(req: dict):
        task = next(m["content"] for m in req["messages"] if m["role"] == "user")
        ids = list((task[:100].lower() + "\x01").encode()); start = len(ids)
        with torch.no_grad():
            while len(ids) < CTX:
                t = int(net(torch.tensor([ids]))[0, -1].argmax())
                if t == 0: break
                ids.append(t)
        return {"choices": [{"message": {"content": bytes(ids[start:]).decode(errors="ignore")}}]}
    uvicorn.run(app, host="127.0.0.1", port=8080)

train() if sys.argv[1] == "train" else serve()
