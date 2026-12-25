import argparse
import json
import math
import random
from pathlib import Path

import torch
from torch import nn

def sample_shape(kind, count, generator):
    if kind == 0:
        p = torch.randn(count, 3, generator=generator)
        p = p / p.norm(dim=1, keepdim=True).clamp_min(1e-6)
    elif kind == 1:
        p = torch.rand(count, 3, generator=generator) * 2 - 1
        face = torch.randint(0, 6, (count,), generator=generator)
        axis = face // 2
        p[torch.arange(count), axis] = torch.where(face % 2 == 0, -1.0, 1.0)
    else:
        theta = torch.rand(count, generator=generator) * (2 * math.pi)
        z = torch.rand(count, generator=generator) * 2 - 1
        radius = torch.sqrt((1-z*z).clamp_min(0))
        p = torch.stack((radius*torch.cos(theta), radius*torch.sin(theta), z), dim=1)
        p[:, :2] *= 0.65
    return p

def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("--steps",type=int,default=1200)
    parser.add_argument("--output",default="artifacts/luqmind-3d")
    parser.add_argument("--seed",type=int,default=17)
    args=parser.parse_args()
    torch.manual_seed(args.seed)
    random.seed(args.seed)
    gen=torch.Generator().manual_seed(args.seed)
    device="cuda" if torch.cuda.is_available() else "cpu"
    points=128
    class PointAutoencoder(nn.Module):
        def __init__(self):
            super().__init__()
            self.encoder=nn.Sequential(nn.Linear(points*3,512),nn.GELU(),nn.Linear(512,256),nn.GELU(),nn.Linear(256,64))
            self.decoder=nn.Sequential(nn.Linear(64,256),nn.GELU(),nn.Linear(256,512),nn.GELU(),nn.Linear(512,points*3),nn.Tanh())
        def forward(self,x):
            z=self.encoder(x.reshape(x.size(0),-1))
            return self.decoder(z).reshape(-1,points,3),z
    data=[]
    for kind in range(3):
        for _ in range(180):
            data.append(sample_shape(kind,points,gen))
    dataset=torch.stack(data)
    out=Path(args.output); out.mkdir(parents=True,exist_ok=True)
    torch.save(dataset, out/"synthetic_pointcloud_training_data.pt")
    model=PointAutoencoder().to(device)
    values=dataset.to(device)
    opt=torch.optim.AdamW(model.parameters(),lr=8e-4)
    losses=[]
    model.train()
    for step in range(args.steps):
        idx=torch.randint(0,len(values),(24,),device=device)
        batch=values[idx]
        reconstruction,latent=model(batch)
        loss=nn.functional.smooth_l1_loss(reconstruction,batch)+0.0005*latent.square().mean()
        opt.zero_grad(set_to_none=True); loss.backward(); opt.step()
        losses.append(float(loss.detach().cpu()))
    model.cpu()
    torch.save(model.state_dict(),out/"luqmind_3d.pt")
    meta={"model":"LuqMind-3D-AE-0.1","architecture":"point-cloud autoencoder","points_per_asset":points,"latent_dimensions":64,"training_shapes":len(dataset),"training_steps":args.steps,"final_loss":losses[-1],"training_data":"procedurally sampled sphere, cube-surface and ellipsoid point clouds","capability":"learned point-cloud reconstruction and latent sampling; not photorealistic text-to-3D"}
    (out/"model.json").write_text(json.dumps(meta,indent=2)+"\n",encoding="utf-8")
    print(json.dumps(meta,indent=2))

if __name__=="__main__":
    main()
