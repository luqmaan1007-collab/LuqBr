import argparse
import json
import math
import random
from pathlib import Path

import torch
from torch import nn

class MeshTransformer(nn.Module):
    def __init__(self, config):
        super().__init__()
        d=config["n_embd"]
        self.token=nn.Embedding(256,d)
        self.position=nn.Embedding(config["block_size"],d)
        layer=nn.TransformerEncoderLayer(d_model=d,nhead=config["n_head"],dim_feedforward=d*4,dropout=0.0,activation="gelu",batch_first=True,norm_first=True)
        self.layers=nn.TransformerEncoder(layer,num_layers=config["n_layer"])
        self.norm=nn.LayerNorm(d)
        self.output=nn.Linear(d,256,bias=False)
        self.output.weight=self.token.weight
    def forward(self,tokens):
        length=tokens.size(1)
        pos=torch.arange(length,device=tokens.device).unsqueeze(0)
        hidden=self.token(tokens)+self.position(pos)
        mask=torch.triu(torch.ones(length,length,device=tokens.device,dtype=torch.bool),diagonal=1)
        return self.output(self.norm(self.layers(hidden,mask=mask)))

def read_meshes(root):
    paths=sorted(Path(root).rglob("*.obj"))
    samples=[]
    for path in paths:
        try:
            text=path.read_text(encoding="utf-8",errors="ignore")
            label_path=path.with_suffix(".txt")
            label=label_path.read_text(encoding="utf-8",errors="ignore").strip() if label_path.is_file() else path.stem.replace("_"," ").replace("-"," ")
            lines=[line.strip() for line in text.splitlines() if line.startswith(("v ","f "))]
            vertices=sum(line.startswith("v ") for line in lines)
            faces=sum(line.startswith("f ") for line in lines)
            if vertices>=16 and faces>=8:
                samples.append(("# LuqBot prompt: "+label[:500]+"\n"+"\n".join(lines)+"\n").encode("utf-8"))
        except OSError:
            pass
    return samples

def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("--data",default="LuqMind/training/mesh_dataset")
    parser.add_argument("--output",default="artifacts/luqbot-mesh")
    parser.add_argument("--steps",type=int,default=3000)
    parser.add_argument("--block-size",type=int,default=1024)
    args=parser.parse_args()
    samples=read_meshes(args.data)
    if len(samples)<8:
        raise SystemExit("Mesh training needs at least 8 valid OBJ files with 16+ vertices and 8+ faces. Run generate_synthetic_meshes.py or add licensed assets to "+args.data)
    stream=b"\n".join(samples)
    if len(stream)<args.block_size+2:
        raise SystemExit("Mesh dataset is too small for the selected block size.")
    config={"vocab_size":256,"block_size":args.block_size,"n_embd":128,"n_head":4,"n_layer":4}
    device="cuda" if torch.cuda.is_available() else "cpu"
    torch.manual_seed(20261225)
    model=MeshTransformer(config).to(device)
    optimizer=torch.optim.AdamW(model.parameters(),lr=2e-4)
    data=torch.tensor(list(stream),dtype=torch.long,device=device)
    losses=[]
    model.train()
    for step in range(args.steps):
        starts=torch.randint(0,len(data)-args.block_size-1,(4,),device=device)
        x=torch.stack([data[i:i+args.block_size] for i in starts])
        y=torch.stack([data[i+1:i+args.block_size+1] for i in starts])
        logits=model(x)
        loss=nn.functional.cross_entropy(logits.reshape(-1,256),y.reshape(-1))
        optimizer.zero_grad(set_to_none=True)
        loss.backward()
        torch.nn.utils.clip_grad_norm_(model.parameters(),1.0)
        optimizer.step()
        if (step+1)%100==0:
            losses.append({"step":step+1,"loss":round(float(loss.detach()),5)})
            print("step",step+1,"loss",round(float(loss.detach()),5),flush=True)
    output=Path(args.output)
    output.mkdir(parents=True,exist_ok=True)
    torch.save(model.cpu().state_dict(),output/"mesh_model.pt")
    metadata={"name":"LuqBot Mesh Transformer","architecture":"byte-level causal Transformer trained on supplied OBJ vertex/face streams","config":config,"training_steps":args.steps,"training_tokens":len(stream),"dataset_files":len(samples),"synthetic_fixture_files":sum(1 for path in Path(args.data).rglob("synthetic_*.obj")),"user_supplied_files":sum(1 for path in Path(args.data).rglob("*.obj") if not path.name.startswith("synthetic_")),"dataset_bytes":len(stream),"final_loss":float(loss.detach()),"loss_history":losses,"output":"OBJ polygon meshes","limitations":"Mesh structure is learned from the supplied OBJ corpus. Text conditioning is a prompt header, not a proven semantic text-to-3D alignment model. Photorealism depends on training data, materials, UVs and texture workflows; this checkpoint alone does not guarantee photorealism."}
    (output/"model.json").write_text(json.dumps(metadata,indent=2),encoding="utf-8")
    (output/"training_manifest.json").write_text(json.dumps({"dataset_files":[str(p) for p in sorted(Path(args.data).rglob("*.obj"))],"dataset_license":"Procedural synthetic_*.obj fixtures are generated locally by the repository bootstrap script and contain no third-party assets. The operator must ensure redistribution and training rights for all other supplied assets."},indent=2),encoding="utf-8")
    print(json.dumps(metadata,indent=2))

if __name__=="__main__":
    main()
