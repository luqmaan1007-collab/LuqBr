// Package m68k implements a deliberately small, instruction-level Motorola 68000-style
// interpreter for ENGCODE projects. It is not a cycle-accurate or binary-compatible emulator.
package m68k

import (
	"fmt"
	"strconv"
	"strings"
)

type CPU struct {
	D [8]uint32
	A [8]uint32
	PC int
	Steps uint64
	Z, N, V, C bool
	Stopped bool
}

type instruction struct { op, size string; args []string; line int; label string }

func splitArgs(s string) []string {
	var out []string
	start, depth := 0, 0
	for i, r := range s {
		switch r { case '(': depth++; case ')': depth--; case ',': if depth == 0 { out=append(out, strings.TrimSpace(s[start:i])); start=i+1 } }
	}
	if strings.TrimSpace(s[start:])!="" { out=append(out,strings.TrimSpace(s[start:])) }
	return out
}

func parseNumber(s string) (uint32,error) {
	s=strings.TrimSpace(s)
	if strings.HasPrefix(s,"#") { s=strings.TrimSpace(s[1:]) }
	if strings.HasPrefix(s,"$") { n,e:=strconv.ParseUint(s[1:],16,32); return uint32(n),e }
	if strings.HasPrefix(s,"%") { n,e:=strconv.ParseUint(s[1:],2,32); return uint32(n),e }
	n,e:=strconv.ParseInt(s,0,32); return uint32(n),e
}

func parse(source string) ([]instruction,map[string]int,error) {
	var code []instruction
	labels:=map[string]int{}
	for i,raw:=range strings.Split(source,"\n") {
		line:=strings.TrimSpace(strings.SplitN(raw,";",2)[0])
		if line=="" { continue }
		if p:=strings.IndexByte(line,':'); p>=0 {
			name:=strings.TrimSpace(line[:p]); if name=="" { return nil,nil,fmt.Errorf("line %d: empty label",i+1) }
			if _,ok:=labels[name];ok{return nil,nil,fmt.Errorf("line %d: duplicate label %q",i+1,name)}
			labels[name]=len(code); line=strings.TrimSpace(line[p+1:]); if line=="" {continue}
		}
		if strings.HasPrefix(line,".") { continue }
		fields:=strings.Fields(line); head:=strings.ToUpper(fields[0]); size:=""
		if p:=strings.LastIndexByte(head,'.');p>=0 { size=head[p+1:];head=head[:p];if size!="B"&&size!="W"&&size!="L"{return nil,nil,fmt.Errorf("line %d: invalid operand size",i+1)} }
		rest:=strings.TrimSpace(line[len(fields[0]):])
		code=append(code,instruction{op:head,size:size,args:splitArgs(rest),line:i+1})
	}
	return code,labels,nil
}

func reg(s string, prefix byte) (int,bool) {
	s=strings.ToUpper(strings.TrimSpace(s))
	if len(s)==2&&s[0]==prefix&&s[1]>='0'&&s[1]<='7' { return int(s[1]-'0'),true }
	return 0,false
}

func value(s string,c *CPU) (uint32,error) {
	s=strings.TrimSpace(s)
	if n,ok:=reg(s,'D');ok{return c.D[n],nil}
	if n,ok:=reg(s,'A');ok{return c.A[n],nil}
	if strings.HasPrefix(s,"#") { return parseNumber(s) }
	return parseNumber(s)
}

func setLogicFlags(c *CPU,v uint32,size string) {
	if size=="B" { v &= 0xff } else if size=="W" { v &= 0xffff }
	c.Z=v==0
	if size=="B" { c.N=v&0x80!=0 } else if size=="W" { c.N=v&0x8000!=0 } else { c.N=v&0x80000000!=0 }
	c.V=false;c.C=false
}

func Run(source string,maxSteps uint64) (CPU,error) {
	c:=CPU{}
	code,labels,err:=parse(source);if err!=nil{return c,err}
	if maxSteps==0 {maxSteps=100000}
	for c.PC>=0&&c.PC<len(code) {
		if c.Steps>=maxSteps{return c,fmt.Errorf("instruction limit (%d) exceeded",maxSteps)}
		in:=code[c.PC];c.PC++;c.Steps++
		need:=func(n int)error{if len(in.args)!=n{return fmt.Errorf("line %d: %s expects %d operand(s)",in.line,in.op,n)};return nil}
		jump:=func(name string)error{target,ok:=labels[strings.TrimSpace(name)];if !ok{return fmt.Errorf("line %d: unknown label %q",in.line,name)};c.PC=target;return nil}
		switch in.op {
		case "NOP":
			if err:=need(0);err!=nil{return c,err}
		case "STOP","RTS":
			c.Stopped=true;return c,nil
		case "MOVE","MOVEQ":
			if err:=need(2);err!=nil{return c,err};n,ok:=reg(in.args[1],'D');if !ok{return c,fmt.Errorf("line %d: destination must be D0-D7",in.line)}
			v,e:=value(in.args[0],&c);if e!=nil{return c,fmt.Errorf("line %d: %w",in.line,e)}
			if in.op=="MOVEQ"&&(v>127&&v<0xffffff80){return c,fmt.Errorf("line %d: MOVEQ immediate must fit signed 8 bits",in.line)}
			if in.size=="B"{c.D[n]=(c.D[n]&0xffffff00)|(v&0xff)}else if in.size=="W"{c.D[n]=(c.D[n]&0xffff0000)|(v&0xffff)}else{c.D[n]=v}
			setLogicFlags(&c,v,in.size)
		case "CLR":
			if err:=need(1);err!=nil{return c,err};n,ok:=reg(in.args[0],'D');if !ok{return c,fmt.Errorf("line %d: CLR currently supports data registers",in.line)};c.D[n]=0;setLogicFlags(&c,0,in.size)
		case "ADD","ADDI","ADDQ","SUB","SUBI","SUBQ","AND","OR","EOR","CMP","CMPI":
			if err:=need(2);err!=nil{return c,err};n,ok:=reg(in.args[1],'D');if !ok{return c,fmt.Errorf("line %d: destination must be D0-D7",in.line)}
			v,e:=value(in.args[0],&c);if e!=nil{return c,fmt.Errorf("line %d: %w",in.line,e)}
			old:=c.D[n];var result uint32
			switch in.op {
			case "ADD","ADDI","ADDQ":result=old+v;c.C=result<old;c.V=(^(old^v)&(old^result)&0x80000000)!=0
			case "SUB","SUBI","SUBQ","CMP","CMPI":result=old-v;c.C=old<v;c.V=((old^v)&(old^result)&0x80000000)!=0
			case "AND":result=old&v
			case "OR":result=old|v
			case "EOR":result=old^v
			}
			carry,overflow:=c.C,c.V
			setLogicFlags(&c,result,in.size)
			if in.op=="CMP"||in.op=="CMPI"{c.C=carry;c.V=overflow}else{c.C=carry;c.V=overflow;c.D[n]=result}
		case "TST":
			if err:=need(1);err!=nil{return c,err};v,e:=value(in.args[0],&c);if e!=nil{return c,fmt.Errorf("line %d: %w",in.line,e)};setLogicFlags(&c,v,in.size)
		case "BRA","JMP":
			if err:=need(1);err!=nil{return c,err};if err:=jump(in.args[0]);err!=nil{return c,err}
		case "BEQ","BNE","BGT","BGE","BLT","BLE","BHI","BLS","BCC","BCS","BPL","BMI":
			if err:=need(1);err!=nil{return c,err}
			take:=false
			switch in.op {case "BEQ":take=c.Z;case "BNE":take=!c.Z;case "BGT":take=!c.Z&&c.N==c.V;case "BGE":take=c.N==c.V;case "BLT":take=c.N!=c.V;case "BLE":take=c.Z||c.N!=c.V;case "BHI":take=!c.C&&!c.Z;case "BLS":take=c.C||c.Z;case "BCC":take=!c.C;case "BCS":take=c.C;case "BPL":take=!c.N;case "BMI":take=c.N}
			if take {if err:=jump(in.args[0]);err!=nil{return c,err}}
		default:return c,fmt.Errorf("line %d: unsupported instruction %s",in.line,in.op)
		}
	}
	c.Stopped=true
	return c,nil
}
