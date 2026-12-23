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
	if err := os.WriteFile(module, []byte("say \"module loaded\"\n"), 0600); err != nil { t.Fatal(err) }
	if err := os.WriteFile(source, []byte("include \"welcome.eng\"\nsay \"main continues\"\n"), 0600); err != nil { t.Fatal(err) }
	loaded, err := loadENGSource(source, map[string]bool{})
	if err != nil { t.Fatal(err) }
	p := parser{lines: strings.Split(loaded, "\n")}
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
	if err := os.WriteFile(a, []byte("include \"b.eng\"\n"), 0600); err != nil { t.Fatal(err) }
	if err := os.WriteFile(b, []byte("include \"a.eng\"\n"), 0600); err != nil { t.Fatal(err) }
	if _, err := loadENGSource(a, map[string]bool{}); err == nil || !strings.Contains(err.Error(), "cycle") {
		t.Fatalf("expected module cycle error, got %v", err)
	}
}


func TestENGCODEProceduresAndRecordTypes(t *testing.T) {
	source := `function greet
say "hello from module"
finish function
type Player
field name text
field score number
field online boolean
finish type
call greet
`
	expanded, err := expandENGDeclarations(source)
	if err != nil { t.Fatal(err) }
	p := parser{lines: strings.Split(expanded, "\n")}
	ast, err := p.block("")
	if err != nil { t.Fatal(err) }
	if len(ast) != 1 || ast[0].kind != "say" || ast[0].text != "hello from module" {
		t.Fatalf("unexpected expanded procedure body: %#v", ast)
	}
}

func TestENGCODEProcedureValidation(t *testing.T) {
	for _, source := range []string{
		"call missing\n",
		"function loop\ncall loop\nfinish function\ncall loop\n",
		"type Item\nfield id number\nfield id text\nfinish type\n",
	} {
		if _, err := expandENGDeclarations(source); err == nil {
			t.Fatalf("expected declaration error for %q", source)
		}
	}
}

func TestENGCODEPackageManagerAndPackageImport(t *testing.T) {
	root := t.TempDir()
	pkg := filepath.Join(root, "greetings")
	if err := os.MkdirAll(pkg, 0700); err != nil { t.Fatal(err) }
	if err := os.WriteFile(filepath.Join(pkg,"package.eng"), []byte("function welcome\nsay \"hello from installed package\"\nfinish function\n"), 0600); err != nil { t.Fatal(err) }
	old, err := os.Getwd(); if err != nil { t.Fatal(err) }
	if err := os.Chdir(root); err != nil { t.Fatal(err) }
	defer os.Chdir(old)
	if err := packageCommand([]string{"init","sample"}); err != nil { t.Fatal(err) }
	if err := packageCommand([]string{"add",pkg}); err != nil { t.Fatal(err) }
	if err := packageCommand([]string{"install"}); err != nil { t.Fatal(err) }
	mainFile := filepath.Join(root,"main.eng")
	if err := os.WriteFile(mainFile, []byte("use package \"greetings\"\ncall welcome\n"), 0600); err != nil { t.Fatal(err) }
	loaded, err := loadENGSource(mainFile,map[string]bool{}); if err != nil { t.Fatal(err) }
	expanded, err := expandENGDeclarations(loaded); if err != nil { t.Fatal(err) }
	if !strings.Contains(expanded,"hello from installed package") { t.Fatalf("package procedure missing: %s",expanded) }
}
