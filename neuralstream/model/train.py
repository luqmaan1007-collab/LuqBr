#!/usr/bin/env python3
"""Train a tiny character-level GRU and export it as ONNX. Research starter only."""
import argparse,json
from pathlib import Path
import torch
from torch import nn
class TinyCharLM(nn.Module):
 def __init__(self,vocab_size,width=64):
  super().__init__();self.embedding=nn.Embedding(vocab_size,width);self.gru=nn.GRU(width,width,batch_first=True);self.output=nn.Linear(width,vocab_size)
 def forward(self,token_ids):
  x=self.embedding(token_ids);x,_=self.gru(x);return self.output(x)
def main():
 p=argparse.ArgumentParser();p.add_argument("--steps",type=int,default=500);p.add_argument("--output",default="model/model.onnx");p.add_argument("--seed",type=int,default=7);a=p.parse_args()
 torch.manual_seed(a.seed);base=Path(__file__).parent;text=(base/"corpus.txt").read_text(encoding="utf-8");alphabet=sorted(set(text));stoi={c:i for i,c in enumerate(alphabet)};data=torch.tensor([stoi[c] for c in text],dtype=torch.long)
 model=TinyCharLM(len(alphabet));opt=torch.optim.AdamW(model.parameters(),lr=.003);model.train();seq=min(48,max(8,len(data)//4))
 for step in range(a.steps):
  starts=torch.randint(0,len(data)-seq-1,(16,));x=torch.stack([data[s:s+seq] for s in starts]);y=torch.stack([data[s+1:s+seq+1] for s in starts]);logits=model(x);loss=nn.functional.cross_entropy(logits.reshape(-1,len(alphabet)),y.reshape(-1));opt.zero_grad();loss.backward();nn.utils.clip_grad_norm_(model.parameters(),1.0);opt.step()
  if (step+1)%max(1,a.steps//5)==0:print("step",step+1,"loss",round(loss.item(),4))
 model.eval();out=Path(a.output);out.parent.mkdir(parents=True,exist_ok=True);sample=torch.zeros((1,8),dtype=torch.long)
 torch.onnx.export(model,sample,str(out),input_names=["token_ids"],output_names=["logits"],dynamic_axes={"token_ids":{0:"batch",1:"sequence"},"logits":{0:"batch",1:"sequence"}},opset_version=17,dynamo=False)
 (out.parent/"tokenizer.json").write_text(json.dumps({"alphabet":alphabet,"stoi":stoi},ensure_ascii=False,indent=2),encoding="utf-8");print("Exported",out,out.stat().st_size,"bytes")
if __name__=="__main__":main()
