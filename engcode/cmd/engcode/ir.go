package main

import (
	"fmt"
	"strconv"
	"strings"
)

type IRType string
const (
	IRVoid IRType="void"
	IRBool IRType="bool"
	IRI8 IRType="i8"; IRI16 IRType="i16"; IRI32 IRType="i32"; IRI64 IRType="i64"
	IRU8 IRType="u8"; IRU16 IRType="u16"; IRU32 IRType="u32"; IRU64 IRType="u64"
	IRF32 IRType="f32"; IRF64 IRType="f64"
	IRPointer IRType="pointer"; IRText IRType="text"
)
type IRTarget string
const (
	TargetNative IRTarget="native"
	TargetSystem IRTarget="system"
	TargetWeb IRTarget="web"
	TargetGame IRTarget="game"
	TargetBackend IRTarget="backend"
	TargetAI IRTarget="ai"
)
type IRModule struct { Name string; Target IRTarget; Functions []IRFunction }
type IRFunction struct { Name string; Parameters []IRParameter; Returns IRType; Blocks []IRBlock }
type IRParameter struct { Name string; Type IRType }
type IRBlock struct { Name string; Instructions []IRInstruction }
type IRInstruction struct { Result string; Op string; Type IRType; Args []string }

// LowerStatementsToIR lowers the currently implemented ENGCODE statement AST.
// Structured effects preserve control-flow boundaries until a control-flow
// graph backend is implemented. No source-to-JavaScript translation occurs.
func LowerStatementsToIR(name string, target IRTarget, statements []statement) (IRModule,error) {
	if name=="" { name="program" }
	block:=IRBlock{Name:"entry"}
	var lower func([]statement)
	lower=func(items []statement) {
		for _,s:=range items {
			switch s.kind {
			case "say": block.Instructions=append(block.Instructions,IRInstruction{Op:"effect",Type:IRVoid,Args:[]string{"say",s.text}})
			case "ask": block.Instructions=append(block.Instructions,IRInstruction{Op:"effect",Type:IRVoid,Args:[]string{"ask",s.text}})
			case "answer": block.Instructions=append(block.Instructions,IRInstruction{Op:"effect",Type:IRVoid,Args:[]string{"answer"}})
			case "repeat":
				block.Instructions=append(block.Instructions,IRInstruction{Op:"effect",Type:IRVoid,Args:[]string{"repeat-start",strconv.Itoa(s.count)}})
				lower(s.yes)
				block.Instructions=append(block.Instructions,IRInstruction{Op:"effect",Type:IRVoid,Args:[]string{"repeat-end"}})
			case "if":
				block.Instructions=append(block.Instructions,IRInstruction{Op:"effect",Type:IRVoid,Args:[]string{"if-start"}})
				lower(s.yes)
				if len(s.no)>0 { block.Instructions=append(block.Instructions,IRInstruction{Op:"effect",Type:IRVoid,Args:[]string{"if-else"}});lower(s.no) }
				block.Instructions=append(block.Instructions,IRInstruction{Op:"effect",Type:IRVoid,Args:[]string{"if-end"}})
			}
		}
	}
	lower(statements)
	block.Instructions=append(block.Instructions,IRInstruction{Op:"return",Type:IRVoid})
	module:=IRModule{Name:name,Target:target,Functions:[]IRFunction{{Name:"main",Returns:IRVoid,Blocks:[]IRBlock{block}}}}
	if err:=VerifyIR(module);err!=nil{return IRModule{},err}
	return module,nil
}

func VerifyIR(m IRModule) error {
	if strings.TrimSpace(m.Name)=="" { return fmt.Errorf("IR module name cannot be empty") }
	switch m.Target { case TargetNative,TargetSystem,TargetWeb,TargetGame,TargetBackend,TargetAI: default:return fmt.Errorf("unsupported IR target %q",m.Target) }
	functions:=map[string]bool{}
	for _,fn:=range m.Functions {
		if !validENGName(fn.Name)||functions[fn.Name] { return fmt.Errorf("invalid or duplicate IR function %q",fn.Name) };functions[fn.Name]=true
		if !validIRType(fn.Returns) { return fmt.Errorf("function %s has invalid return type %q",fn.Name,fn.Returns) }
		values:=map[string]IRType{};params:=map[string]bool{}
		for _,p:=range fn.Parameters { if !validENGName(p.Name)||!validIRType(p.Type)||p.Type==IRVoid||params[p.Name] { return fmt.Errorf("function %s has invalid or duplicate parameter %q",fn.Name,p.Name) };params[p.Name]=true;values[p.Name]=p.Type }
		if len(fn.Blocks)==0{return fmt.Errorf("function %s has no basic blocks",fn.Name)}
		blocks:=map[string]bool{}
		for _,b:=range fn.Blocks {
			if !validENGName(b.Name)||blocks[b.Name] { return fmt.Errorf("function %s has invalid or duplicate block %q",fn.Name,b.Name) };blocks[b.Name]=true
			if len(b.Instructions)==0{return fmt.Errorf("function %s block %s is empty",fn.Name,b.Name)}
			terminated:=false;regions:=[]string{}
			for i,ins:=range b.Instructions {
				if terminated{return fmt.Errorf("instruction after terminator in %s/%s",fn.Name,b.Name)}
				switch ins.Op {
				case "effect":
					if ins.Result!=""||ins.Type!=IRVoid||len(ins.Args)==0{return fmt.Errorf("invalid effect in %s/%s",fn.Name,b.Name)}
					switch ins.Args[0] {
					case "say","ask": if len(ins.Args)!=2{return fmt.Errorf("%s expects one text argument",ins.Args[0])}
					case "answer": if len(ins.Args)!=1{return fmt.Errorf("answer takes no arguments")}
					case "http-request": if len(ins.Args)!=5 || (ins.Args[1]!="GET" && ins.Args[1]!="POST" && ins.Args[1]!="PUT" && ins.Args[1]!="PATCH" && ins.Args[1]!="DELETE") || strings.TrimSpace(ins.Args[2])=="" { return fmt.Errorf("invalid http-request effect") }
					case "if-start": if len(ins.Args)!=1{return fmt.Errorf("if-start takes no arguments")};regions=append(regions,"if")
					case "if-else": if len(ins.Args)!=1||len(regions)==0||regions[len(regions)-1]!="if"{return fmt.Errorf("unmatched if-else")}
					case "if-end": if len(ins.Args)!=1||len(regions)==0||regions[len(regions)-1]!="if"{return fmt.Errorf("unmatched if-end")};regions=regions[:len(regions)-1]
					case "repeat-start": if len(ins.Args)!=2||regionsCount(ins.Args[1])<0{return fmt.Errorf("invalid repeat-start")};regions=append(regions,"repeat")
					case "repeat-end": if len(ins.Args)!=1||len(regions)==0||regions[len(regions)-1]!="repeat"{return fmt.Errorf("unmatched repeat-end")};regions=regions[:len(regions)-1]
					default:return fmt.Errorf("unknown IR effect %q",ins.Args[0])
					}
				case "const":
					if !validENGName(ins.Result)||!isScalarIRType(ins.Type)||len(ins.Args)!=1{return fmt.Errorf("invalid const instruction")}
				case "add","sub","mul":
					if !validENGName(ins.Result)||!isIntegerIRType(ins.Type)||len(ins.Args)!=2{return fmt.Errorf("invalid %s instruction",ins.Op)}
					for _,a:=range ins.Args{if values[a]!=ins.Type{return fmt.Errorf("%s expects %s operand %q",ins.Op,ins.Type,a)}}
				case "load":
					if !validENGName(ins.Result)||!validIRType(ins.Type)||ins.Type==IRVoid||len(ins.Args)!=1||values[ins.Args[0]]!=IRPointer{return fmt.Errorf("invalid load instruction")}
				case "store":
					if len(ins.Args)!=2||values[ins.Args[0]]!=IRPointer||values[ins.Args[1]]==""{return fmt.Errorf("invalid store instruction")}
				case "call":
					if !validENGName(ins.Result)||len(ins.Args)<1||!validIRType(ins.Type){return fmt.Errorf("invalid call instruction")}
				case "return":
					if ins.Result!=""||len(ins.Args)>1{return fmt.Errorf("invalid return instruction")}
					if fn.Returns==IRVoid&&len(ins.Args)!=0{return fmt.Errorf("void function returns a value")}
					if fn.Returns!=IRVoid&&(len(ins.Args)!=1||values[ins.Args[0]]!=fn.Returns){return fmt.Errorf("function %s return type mismatch",fn.Name)}
					terminated=true
				default:return fmt.Errorf("unknown IR operation %q",ins.Op)
				}
				if ins.Result!="" { if _,ok:=values[ins.Result];ok{return fmt.Errorf("SSA value %q defined twice",ins.Result)};values[ins.Result]=ins.Type }
				if i==len(b.Instructions)-1&&!terminated{return fmt.Errorf("function %s block %s is missing a terminator",fn.Name,b.Name)}
			}
			if len(regions)>0{return fmt.Errorf("function %s has unclosed %s region",fn.Name,regions[len(regions)-1])}
		}
	}
	return nil
}
func regionsCount(s string) int { n,e:=strconv.Atoi(s);if e!=nil||n<0||n>1000000{return -1};return n }
func validIRType(t IRType)bool{switch t{case IRVoid,IRBool,IRI8,IRI16,IRI32,IRI64,IRU8,IRU16,IRU32,IRU64,IRF32,IRF64,IRPointer,IRText:return true};return false}
func isIntegerIRType(t IRType)bool{switch t{case IRI8,IRI16,IRI32,IRI64,IRU8,IRU16,IRU32,IRU64:return true};return false}
func isScalarIRType(t IRType)bool{return t!=IRVoid&&validIRType(t)}
