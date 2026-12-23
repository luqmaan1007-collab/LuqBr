package main

import (
	"strings"
	"testing"
)

func TestVerifyIRAcceptsTypedNativeFunction(t *testing.T) {
	m := IRModule{Name: "arithmetic", Target: TargetNative, Functions: []IRFunction{{
		Name: "sum", Parameters: []IRParameter{{Name: "left", Type: IRI32}, {Name: "right", Type: IRI32}}, Returns: IRI32,
		Blocks: []IRBlock{{Name: "entry", Instructions: []IRInstruction{
			{Result: "total", Op: "add", Type: IRI32, Args: []string{"left", "right"}},
			{Op: "return", Args: []string{"total"}},
		}}},
	}}}
	if err := VerifyIR(m); err != nil { t.Fatalf("valid IR rejected: %v", err) }
}

func TestVerifyIRRejectsTypeMismatch(t *testing.T) {
	m := IRModule{Name: "bad", Target: TargetSystem, Functions: []IRFunction{{
		Name: "sum", Parameters: []IRParameter{{Name: "left", Type: IRI32}, {Name: "right", Type: IRU32}}, Returns: IRI32,
		Blocks: []IRBlock{{Name: "entry", Instructions: []IRInstruction{
			{Result: "total", Op: "add", Type: IRI32, Args: []string{"left", "right"}},
			{Op: "return", Args: []string{"total"}},
		}}},
	}}}
	if err := VerifyIR(m); err == nil || !strings.Contains(err.Error(), "expects i32") { t.Fatalf("expected typed operand error, got %v", err) }
}

func TestVerifyIRRejectsMissingTerminatorAndDuplicateSSA(t *testing.T) {
	cases := []IRModule{
		{Name: "unterminated", Target: TargetNative, Functions: []IRFunction{{Name:"main", Returns:IRVoid, Blocks:[]IRBlock{{Name:"entry", Instructions:[]IRInstruction{{Result:"x",Op:"const",Type:IRI32,Args:[]string{"1"}}}}}}}},
		{Name: "duplicate", Target: TargetNative, Functions: []IRFunction{{Name:"main", Returns:IRVoid, Blocks:[]IRBlock{{Name:"entry", Instructions:[]IRInstruction{{Result:"x",Op:"const",Type:IRI32,Args:[]string{"1"}},{Result:"x",Op:"const",Type:IRI32,Args:[]string{"2"}},{Op:"return"}}}}}}},
	}
	for _, m := range cases { if err := VerifyIR(m); err == nil { t.Errorf("expected invalid IR to be rejected: %s", m.Name) } }
}

func TestVerifyIRAcceptsAllDeclaredExecutionDomains(t *testing.T) {
	for _, target := range []IRTarget{TargetNative,TargetSystem,TargetWeb,TargetGame,TargetBackend,TargetAI} {
		m:=IRModule{Name:"empty-test",Target:target}
		if err:=VerifyIR(m); err!=nil { t.Errorf("target %s rejected: %v",target,err) }
	}
}
