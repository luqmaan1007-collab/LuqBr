import random, numpy as np, torch, torch.nn as nn, torch.nn.functional as F, onnxruntime as ort
CTX = 512
class Block(nn.Module):
    def __init__(s, d):
        super().__init__()
        s.a, s.b = nn.LayerNorm(d), nn.LayerNorm(d)
        s.qkv, s.o = nn.Linear(d, 3*d), nn.Linear(d, d)
        s.ff = nn.Sequential(nn.Linear(d, 4*d), nn.GELU(), nn.Linear(4*d, d))
    def forward(s, x):
        B, T, D = x.shape
        q, k, v = [t.reshape(B, T, 6, D//6).transpose(1, 2) for t in s.qkv(s.a(x)).chunk(3, -1)]
        m = torch.ones(T, T).triu(1).bool()
        w = (q @ k.transpose(-1, -2) / (D//6)**0.5).masked_fill(m, -1e9).softmax(-1)
        x = x + s.o((w @ v).transpose(1, 2).reshape(B, T, D))
        return x + s.ff(s.b(x))
class GPT(nn.Module):
    def __init__(s, d=192):
        super().__init__()
        s.tok, s.pos = nn.Embedding(256, d), nn.Embedding(CTX, d)
        s.body = nn.Sequential(*[Block(d) for _ in range(4)])
        s.out = nn.Linear(d, 256)
    def forward(s, x):
        return s.out(s.body(s.tok(x) + s.pos(torch.arange(x.shape[1]))))

def example():
    name = random.choice(["counter", "todo list", "dice roller"])
    color = random.choice(["red", "blue", "green", "purple", "orange", "black"])
    ui, js = {
      "counter": ('<h2 id="o">0</h2><button id="b">+1</button>', 'let n=0;b.onclick=()=>o.textContent=++n'),
      "todo list": ('<input id="i"><button id="b">Add</button><ul id="l"></ul>',
                    'b.onclick=()=>{const x=document.createElement("li");x.textContent=i.value;l.append(x);i.value=""}'),
      "dice roller": ('<h2 id="o">-</h2><button id="b">Roll</button>', 'b.onclick=()=>o.textContent=1+Math.floor(Math.random()*6)'),
    }[name]
    return f'make a {color} {name}\x01<!doctype html>\n<h1 style="color:{color}">{name}</h1>\n{ui}\n<script>{js}</script>\x00'

net = GPT(); opt = torch.optim.AdamW(net.parameters(), 1e-3)
for step in range(2500):
    rows = [list(example().encode()) for _ in range(24)]
    n = max(map(len, rows))
    x = torch.tensor([r + [0]*(n-len(r)) for r in rows])
    y = x[:, 1:].clone()
    for i, r in enumerate(rows): y[i, len(r)-1:] = -100
    loss = F.cross_entropy(net(x[:, :-1]).flatten(0, 1), y.flatten(), ignore_index=-100)
    opt.zero_grad(); loss.backward(); opt.step()
    if step % 100 == 0: print(step, loss.item(), flush=True)
net.eval()
torch.onnx.export(net, torch.zeros(1, CTX, dtype=torch.long), "pages/model.onnx",
                  input_names=["x"], output_names=["y"], opset_version=17, dynamo=False)
s = ort.InferenceSession("pages/model.onnx")
ids = list(b"make a blue counter\x01"); start = len(ids)
while len(ids) < CTX:
    x = np.zeros((1, CTX), np.int64); x[0, :len(ids)] = ids
    t = int(s.run(None, {"x": x})[0][0, len(ids)-1].argmax())
    if t == 0: break
    ids.append(t)
print("SAMPLE:\n" + bytes(ids[start:]).decode(errors="ignore"))
