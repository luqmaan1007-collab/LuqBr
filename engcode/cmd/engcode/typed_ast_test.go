package main

import "testing"

func TestBuildTypedASTAssignsSemanticTypes(t *testing.T) {
    source := []statement{
        {kind:"say", text:"hello", line:1},
        {kind:"if", line:2, yes:[]statement{{kind:"repeat", count:2, line:3, yes:[]statement{{kind:"answer", line:4}}}}},
    }
    typed, err := BuildTypedAST("sample", TargetGame, source)
    if err != nil { t.Fatal(err) }
    if typed.Name != "sample" || typed.Target != TargetGame || len(typed.Nodes) != 2 { t.Fatalf("unexpected typed module: %#v", typed) }
    if typed.Nodes[0].Type != IRVoid { t.Fatalf("say type = %q, want void", typed.Nodes[0].Type) }
    conditional := typed.Nodes[1]
    if conditional.Type != IRBool || len(conditional.Then) != 1 || conditional.Then[0].Kind != "repeat" { t.Fatalf("conditional was not typed/lowered: %#v", conditional) }
}

func TestCompilationPipelineLowersTypedASTToVerifiedIR(t *testing.T) {
    typed, err := BuildTypedAST("sample", TargetNative, []statement{{kind:"say",text:"hello",line:1}})
    if err != nil { t.Fatal(err) }
    var instructions []IRInstruction
    if err := lowerTypedAST(typed.Nodes, &instructions); err != nil { t.Fatal(err) }
    instructions = append(instructions, IRInstruction{Op:"return",Type:IRVoid})
    module := IRModule{Name:typed.Name,Target:typed.Target,Functions:[]IRFunction{{Name:"main",Returns:IRVoid,Blocks:[]IRBlock{{Name:"entry",Instructions:instructions}}}}}
    if err := VerifyIR(module); err != nil { t.Fatalf("typed AST IR failed verification: %v", err) }
}

func TestBuildTypedASTRejectsInvalidTargetAndRepeat(t *testing.T) {
    if _, err := BuildTypedAST("x", "unknown", nil); err == nil { t.Fatal("expected invalid target error") }
    if _, err := BuildTypedAST("x", TargetNative, []statement{{kind:"repeat",count:-1,line:9}}); err == nil { t.Fatal("expected invalid repeat error") }
}
