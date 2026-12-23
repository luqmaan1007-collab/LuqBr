package main

import (
 "bytes"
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
