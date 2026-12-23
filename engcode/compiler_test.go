package engcode_test

import (
	"os"
	"os/exec"
	"path/filepath"
	"testing"
)

func TestCompilerBuildsAndRuns(t *testing.T) {
	root:=t.TempDir()
	source:=filepath.Join(root,"test.eng")
	if err:=os.WriteFile(source,[]byte("say \"hello from ENGCODE\"\nrepeat 2 times\n    say \"again\"\nfinish repeat\n"),0600);err!=nil{t.Fatal(err)}
	binary:=filepath.Join(root,"program")
	cmd:=exec.Command("go","run","./cmd/engcode","build",source,"-o",binary)
	if output,err:=cmd.CombinedOutput();err!=nil{t.Fatalf("compiler failed: %v\n%s",err,output)}
	output,err:=exec.Command(binary).CombinedOutput()
	if err!=nil{t.Fatal(err)}
	want:="hello from ENGCODE\nagain\nagain\n"
	if string(output)!=want{t.Fatalf("output mismatch\nwant: %q\n got: %q",want,output)}
}
