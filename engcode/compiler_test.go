package engcode_test

import (
	"os"
	"os/exec"
	"path/filepath"
	"testing"
	"strings"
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

func TestRuntimeExecutesENGCODEWithoutNativeCodeGeneration(t *testing.T) {
	root := t.TempDir()
	source := filepath.Join(root, "runtime.eng")
	program := "say \"Ready?\"\nask \"Answer yes or no: \"\nif the answer is yes\n    repeat 2 times\n        say \"running\"\n    finish repeat\notherwise\n    say \"stopped\"\nfinish if\nsay the answer\n"
	if err := os.WriteFile(source, []byte(program), 0600); err != nil { t.Fatal(err) }
	cmd := exec.Command("go", "run", "./cmd/engcode", "run", source)
	cmd.Stdin = strings.NewReader("yes\n")
	output, err := cmd.CombinedOutput()
	if err != nil { t.Fatalf("ENGCODE runtime failed: %v\n%s", err, output) }
	want := "Ready?\nAnswer yes or no: running\nrunning\nyes\n"
	if string(output) != want { t.Fatalf("output mismatch\nwant: %q\n got: %q", want, output) }
}
