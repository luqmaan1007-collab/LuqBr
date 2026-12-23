package main

import (
 "bytes"
 "os"
 "path/filepath"
 "strings"
 "testing"
)

func TestEmitUsesValidIndentedC(t *testing.T) {
 statements:=[]statement{
  {kind:"say",text:"hello"},
  {kind:"ask",text:"name?"},
  {kind:"answer"},
 }
 var out bytes.Buffer
 emit(statements,&out,1)
 got:=out.String()
 for _,want:=range []string{
  "    printf(\"%s\\n\", \"hello\");",
  "    printf(\"%s\", \"name?\");",
  "    printf(\"%s\\n\", answer);",
 } {
  if !strings.Contains(got,want){t.Fatalf("generated C missing %q:\n%s",want,got)}
 }
 if strings.Contains(got,"%!n("){t.Fatalf("generated C contains fmt formatting error:\n%s",got)}
}

func TestENGCODENativeModuleInclude(t *testing.T) {
	root := t.TempDir()
	module := filepath.Join(root, "welcome.eng")
	source := filepath.Join(root, "main.eng")
	if err := os.WriteFile(module, []byte("say \"module loaded\"\\n"), 0600); err != nil { t.Fatal(err) }
	if err := os.WriteFile(source, []byte("include \"welcome.eng\"\\nsay \"main continues\"\\n"), 0600); err != nil { t.Fatal(err) }
	loaded, err := loadENGSource(source, map[string]bool{})
	if err != nil { t.Fatal(err) }
	p := parser{lines: strings.Split(loaded, "\\n")}
	ast, err := p.block("")
	if err != nil { t.Fatal(err) }
	if len(ast) != 2 || ast[0].text != "module loaded" || ast[1].text != "main continues" {
		t.Fatalf("unexpected expanded module AST: %#v", ast)
	}
}

func TestENGCODENativeModuleCycleRejected(t *testing.T) {
	root := t.TempDir()
	a := filepath.Join(root, "a.eng")
	b := filepath.Join(root, "b.eng")
	if err := os.WriteFile(a, []byte("include \"b.eng\"\\n"), 0600); err != nil { t.Fatal(err) }
	if err := os.WriteFile(b, []byte("include \"a.eng\"\\n"), 0600); err != nil { t.Fatal(err) }
	if _, err := loadENGSource(a, map[string]bool{}); err == nil || !strings.Contains(err.Error(), "cycle") {
		t.Fatalf("expected module cycle error, got %v", err)
	}
}
