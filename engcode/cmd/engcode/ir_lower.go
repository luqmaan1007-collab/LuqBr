package main

import (
	"fmt"
	"path/filepath"
	"strconv"
	"strings"
)

// parseSourceIR is the single source-loading and front-end entry used by
// check, run, and native build. It lowers parsed ENGCODE into the shared IR.
func parseSourceIR(path string, target IRTarget) (IRModule,error) {
	loaded,err:=loadENGSource(path,map[string]bool{});if err!=nil{return IRModule{},err}
	loaded,err=expandENGDeclarations(loaded);if err!=nil{return IRModule{},err}
	p:=parser{lines:strings.Split(loaded,"\n")}
	ast,err:=p.block("");if err!=nil{return IRModule{},err}
	name:=strings.TrimSuffix(filepath.Base(path),filepath.Ext(path))
	return LowerStatementsToIR(name,target,ast)
}

// statementsFromIR reconstructs the supported interpreter/native-emitter AST
// from the validated effect IR. This keeps IR as the mandatory boundary
// between parsing and execution while legacy backends are migrated.
func statementsFromIR(m IRModule) ([]statement,error) {
	if err:=VerifyIR(m);err!=nil{return nil,err}
	if len(m.Functions)!=1||m.Functions[0].Name!="main"||len(m.Functions[0].Blocks)!=1 {
		return nil,fmt.Errorf("legacy runtime currently requires one main function and one block")
	}
	ins:=m.Functions[0].Blocks[0].Instructions
	pos:=0
	var parse func(end string)([]statement,error)
	parse=func(end string)([]statement,error){
		var out []statement
		for pos<len(ins) {
			i:=ins[pos];pos++
			if i.Op=="return" { if end!="" {return nil,fmt.Errorf("unexpected return inside %s",end)};return out,nil }
			if i.Op!="effect"||len(i.Args)==0{return nil,fmt.Errorf("legacy runtime cannot lower IR operation %q",i.Op)}
			switch i.Args[0] {
			case "say":out=append(out,statement{kind:"say",text:i.Args[1]})
			case "ask":out=append(out,statement{kind:"ask",text:i.Args[1]})
			case "answer":out=append(out,statement{kind:"answer"})
			case "if-start":
				yes,err:=parse("if");if err!=nil{return nil,err}
				s:=statement{kind:"if",yes:yes}
				if pos<len(ins)&&ins[pos].Op=="effect"&&len(ins[pos].Args)>0&&ins[pos].Args[0]=="if-else" {
					pos++;s.no,err=parse("if");if err!=nil{return nil,err}
				}
				if pos>=len(ins)||ins[pos].Op!="effect"||len(ins[pos].Args)==0||ins[pos].Args[0]!="if-end"{return nil,fmt.Errorf("IR if region is not closed")}
				pos++;out=append(out,s)
			case "repeat-start":
				n,err:=strconv.Atoi(i.Args[1]);if err!=nil{return nil,err}
				body,err:=parse("repeat");if err!=nil{return nil,err}
				if pos>=len(ins)||ins[pos].Op!="effect"||len(ins[pos].Args)==0||ins[pos].Args[0]!="repeat-end"{return nil,fmt.Errorf("IR repeat region is not closed")}
				pos++;out=append(out,statement{kind:"repeat",count:n,yes:body})
			case "if-else","if-end","repeat-end":
				if end==""{return nil,fmt.Errorf("unmatched IR control marker %q",i.Args[0])}
				if (end=="if"&&i.Args[0]=="if-else")||(end=="if"&&i.Args[0]=="if-end")||(end=="repeat"&&i.Args[0]=="repeat-end"){pos--;return out,nil}
				return nil,fmt.Errorf("mismatched IR control marker %q",i.Args[0])
			default:return nil,fmt.Errorf("unsupported IR effect %q",i.Args[0])
			}
		}
		if end!=""{return nil,fmt.Errorf("unterminated IR %s region",end)}
		return nil,fmt.Errorf("IR function has no return")
	}
	return parse("")
}
