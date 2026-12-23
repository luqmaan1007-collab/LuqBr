package main

import "testing"

func TestLowerStatementsToIRAndRoundTrip(t *testing.T) {
	source:=`say "Start"
repeat 2 times
say "Again"
finish repeat
if the answer is yes
say "Yes"
otherwise
say "No"
finish if
say the answer`
	p:=parser{lines:splitLines(source)}
	ast,err:=p.block("")
	if err!=nil{t.Fatal(err)}
	module,err:=LowerStatementsToIR("roundtrip",TargetNative,ast)
	if err!=nil{t.Fatalf("lowering failed: %v",err)}
	if err=VerifyIR(module);err!=nil{t.Fatalf("IR verification failed: %v",err)}
	got,err:=statementsFromIR(module)
	if err!=nil{t.Fatalf("IR reconstruction failed: %v",err)}
	if len(got)!=4||got[0].kind!="say"||got[1].kind!="repeat"||got[2].kind!="if"||got[3].kind!="answer"{t.Fatalf("unexpected reconstructed AST: %#v",got)}
	if got[1].count!=2||len(got[1].yes)!=1||len(got[2].yes)!=1||len(got[2].no)!=1{t.Fatalf("nested control flow was not preserved: %#v",got)}
}

func TestParseSourceIRLoadsIncludesAndPackagesBeforeLowering(t *testing.T) {
	dir:=t.TempDir()
	path:=dir+"/hello.eng"
	if err:=writeTestFile(path,"say \"IR pipeline works\"\n");err!=nil{t.Fatal(err)}
	module,err:=parseSourceIR(path,TargetNative)
	if err!=nil{t.Fatalf("source-to-IR pipeline failed: %v",err)}
	if module.Name!="hello"||module.Target!=TargetNative||len(module.Functions)!=1{t.Fatalf("unexpected module: %#v",module)}
}
