import argparse
import json
from pathlib import Path

import torch
from torch import nn

def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("--checkpoint",default="artifacts/luqmind-3d")
    parser.add_argument("--output",default="artifacts/generated/luqmind-shape.obj")
    parser.add_argument("--seed",type=int,default=9)
    args=parser.parse_args()
    root=Path(args.checkpoint)
    meta=json.loads((root/"model.json").read_text())
    points=int(meta["points_per_asset"])
    class Model(nn.Module):
        def __init__(self):
            super().__init__()
            self.encoder=nn.Sequential(nn.Linear(points*3,512),nn.GELU(),nn.Linear(512,256),nn.GELU(),nn.Linear(256,64))
            self.decoder=nn.Sequential(nn.Linear(64,256),nn.GELU(),nn.Linear(256,512),nn.GELU(),nn.Linear(512,points*3),nn.Tanh())
        def forward(self,z): return self.decoder(z).reshape(-1,points,3)
    model=Model()
    model.load_state_dict(torch.load(root/"luqmind_3d.pt",map_location="cpu",weights_only=True))
    model.eval()
    torch.manual_seed(args.seed)
    with torch.inference_mode():
        latent=torch.randn(1,64)*0.45
        cloud=model(latent)[0]
    target=Path(args.output); target.parent.mkdir(parents=True,exist_ok=True)
    lines=["# LuqMind learned point cloud export"]
    for x,y,z in cloud.tolist(): lines.append("v %.6f %.6f %.6f"%(x,y,z))
    target.write_text("\n".join(lines)+"\n",encoding="utf-8")
    print(json.dumps({"output":str(target),"vertices":points,"model":meta["model"],"note":"Point-cloud OBJ; no faces or photorealistic materials."}))

if __name__=="__main__": main()
