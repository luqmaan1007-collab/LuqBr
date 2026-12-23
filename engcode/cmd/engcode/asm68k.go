package main

import (
	"bufio"
	"fmt"
	"os"
	"strconv"
	"strings"
)

const m68kMemorySize = 1 << 20

type m68kCPU struct {
	D [8]uint32
	A [8]uint32
	PC int
	SR uint16
	Mem []byte
	Stopped bool
	steps int
}

type m68kInstruction struct {
	op string
	args []string
	line int
}

func splitM68kOperands(s string) []string {
	var out []string
	start, depth := 0, 0
	for i, r := range s {
		switch r {
		case '(' : depth++
		case ')' : depth--
		case ',':
			if depth == 0 { out = append(out, strings.TrimSpace(s[start:i])); start = i+1 }
		}
	}
	if strings.TrimSpace(s[start:]) != "" { out = append(out, strings.TrimSpace(s[start:])) }
	return out
}

func parseM68kNumber(s string) (uint32, error) {
	s = strings.TrimSpace(s)
	s = strings.TrimPrefix(s, "#")
	if strings.HasPrefix(s, "$") { n,e:=strconv.ParseUint(s[1:],16,32); return uint32(n),e }
	if strings.HasPrefix(strings.ToLower(s), "0x") { n,e:=strconv.ParseUint(s[2:],16,32); return uint32(n),e }
	n,e:=strconv.ParseInt(s,0,32); return uint32(n),e
}

func parseM68k(source string) ([]m68kInstruction, map[string]int, error) {
	var code []m68kInstruction
	labels:=map[string]int{}
	for lineNo, raw:=range strings.Split(source,"\n") {
		line:=strings.TrimSpace(raw)
		if line=="" || strings.HasPrefix(line,";") || strings.HasPrefix(line,"#") { continue }
		if i:=strings.Index(line,";"); i>=0 { line=strings.TrimSpace(line[:i]) }
		if i:=strings.Index(line,":"); i>=0 {
			label:=strings.TrimSpace(line[:i])
			if label!="" {
				if _,ok:=labels[strings.ToLower(label)];ok{return nil,nil,fmt.Errorf("line %d: duplicate label %q",lineNo+1,label)}
				labels[strings.ToLower(label)]=len(code)
			}
			line=strings.TrimSpace(line[i+1:]); if line=="" {continue}
		}
		if strings.HasPrefix(line,".") { continue }
		fields:=strings.Fields(line); if len(fields)==0 {continue}
		op:=strings.ToUpper(fields[0]); if i:=strings.Index(op,"."); i>=0 { op=op[:i] }; rest:=strings.TrimSpace(strings.TrimPrefix(line,fields[0]))
		code=append(code,m68kInstruction{op:op,args:splitM68kOperands(rest),line:lineNo+1})
	}
	return code,labels,nil
}

func (c *m68kCPU) readOperand(s string, labels map[string]int) (uint32,error) {
	s=strings.TrimSpace(s)
	if strings.HasPrefix(s,"#") { return parseM68kNumber(s) }
	if len(s)==2 && (s[0]=='D'||s[0]=='d') && s[1]>='0'&&s[1]<='7' { return c.D[s[1]-'0'],nil }
	if len(s)==2 && (s[0]=='A'||s[0]=='a') && s[1]>='0'&&s[1]<='7' { return c.A[s[1]-'0'],nil }
	if strings.HasPrefix(s,"(")&&strings.HasSuffix(s,")") {
		inner:=strings.TrimSpace(s[1:len(s)-1])
		if len(inner)==2&&(inner[0]=='A'||inner[0]=='a')&&inner[1]>='0'&&inner[1]<='7' { return c.readLong(c.A[inner[1]-'0']),nil }
	}
	if strings.HasPrefix(s,"(")&&strings.HasSuffix(s,")+") {
		inner:=strings.TrimSpace(s[1:len(s)-2])
		if len(inner)==2&&(inner[0]=='A'||inner[0]=='a')&&inner[1]>='0'&&inner[1]<='7' { n:=inner[1]-'0'; v:=c.readLong(c.A[n]); c.A[n]+=4; return v,nil }
	}
	if pc,ok:=labels[strings.ToLower(s)];ok{return uint32(pc),nil}
	return parseM68kNumber(s)
}

func (c *m68kCPU) writeOperand(s string, value uint32) error {
	s=strings.TrimSpace(s)
	if len(s)==2&&(s[0]=='D'||s[0]=='d')&&s[1]>='0'&&s[1]<='7' { c.D[s[1]-'0']=value;return nil }
	if len(s)==2&&(s[0]=='A'||s[0]=='a')&&s[1]>='0'&&s[1]<='7' { c.A[s[1]-'0']=value;return nil }
	if strings.HasPrefix(s,"(")&&strings.HasSuffix(s,")") {
		inner:=strings.TrimSpace(s[1:len(s)-1])
		if len(inner)==2&&(inner[0]=='A'||inner[0]=='a')&&inner[1]>='0'&&inner[1]<='7' { c.writeLong(c.A[inner[1]-'0'],value);return nil }
	}
	return fmt.Errorf("unsupported destination %q",s)
}

func (c *m68kCPU) readLong(addr uint32) uint32 {
	a:=int(addr)%len(c.Mem); return uint32(c.Mem[a])<<24|uint32(c.Mem[(a+1)%len(c.Mem)])<<16|uint32(c.Mem[(a+2)%len(c.Mem)])<<8|uint32(c.Mem[(a+3)%len(c.Mem)])
}
func (c *m68kCPU) writeLong(addr,value uint32) {
	a:=int(addr)%len(c.Mem); c.Mem[a]=byte(value>>24);c.Mem[(a+1)%len(c.Mem)]=byte(value>>16);c.Mem[(a+2)%len(c.Mem)]=byte(value>>8);c.Mem[(a+3)%len(c.Mem)]=byte(value)
}
func (c *m68kCPU) setNZ(v uint32) { c.SR &^= 0x0f; if v==0 {c.SR|=4};if v&0x80000000!=0{c.SR|=8} }
func (c *m68kCPU) condition(op string) bool {
	z:=c.SR&4!=0;n:=c.SR&8!=0;v:=c.SR&2!=0
	switch op {case "BRA","JMP":return true;case "BEQ":return z;case "BNE":return !z;case "BGT":return !z&&n==v;case "BGE":return n==v;case "BLT":return n!=v;case "BLE":return z||n!=v;case "BCC":return c.SR&1==0;case "BCS":return c.SR&1!=0}
	return false
}

func runM68k(source string, out *bufio.Writer) error {
	code,labels,err:=parseM68k(source);if err!=nil{return err}
	c:=m68kCPU{Mem:make([]byte,m68kMemorySize)};c.A[7]=m68kMemorySize-4
	for c.PC<len(code)&&!c.Stopped {
		if c.steps>=1000000{return fmt.Errorf("68k execution limit reached (1000000 instructions)")}
		c.steps++;ins:=code[c.PC];c.PC++;a:=ins.args
		need:=func(n int)error{if len(a)!=n{return fmt.Errorf("line %d: %s expects %d operand(s)",ins.line,ins.op,n)};return nil}
		val:=func(i int)(uint32,error){if i>=len(a){return 0,fmt.Errorf("missing operand")};return c.readOperand(a[i],labels)}
		switch ins.op {
		case "NOP":
		case "STOP": c.Stopped=true
		case "RTS":
			if c.A[7] >= uint32(len(c.Mem)-4) {
				return fmt.Errorf("line %d: stack underflow on RTS", ins.line)
			}
			c.PC = int(c.readLong(c.A[7]))
			c.A[7] += 4
			if c.PC < 0 || c.PC > len(code) {
				return fmt.Errorf("line %d: RTS return address is invalid", ins.line)
			}
		case "MOVEQ":
			if err:=need(2);err!=nil{return err};v,e:=val(0);if e!=nil{return fmt.Errorf("line %d: %w",ins.line,e)};if len(a[1])!=2||a[1][0]!='D'{return fmt.Errorf("line %d: MOVEQ destination must be D0-D7",ins.line)};c.D[a[1][1]-'0']=uint32(int32(int8(v)));c.setNZ(c.D[a[1][1]-'0'])
		case "MOVE","MOVE.L","MOVE.W","MOVE.B":
			if err:=need(2);err!=nil{return err};v,e:=val(0);if e!=nil{return fmt.Errorf("line %d: %w",ins.line,e)};if e=c.writeOperand(a[1],v);e!=nil{return fmt.Errorf("line %d: %w",ins.line,e)};c.setNZ(v)
		case "LEA":
			if err:=need(2);err!=nil{return err};v,e:=val(0);if e!=nil{return fmt.Errorf("line %d: %w",ins.line,e)};if len(a[1])!=2||a[1][0]!='A'{return fmt.Errorf("line %d: LEA destination must be A0-A7",ins.line)};c.A[a[1][1]-'0']=v
		case "ADD","ADDI","SUB","SUBI","AND","OR","EOR":
			if err:=need(2);err!=nil{return err};x,e:=val(0);if e!=nil{return fmt.Errorf("line %d: %w",ins.line,e)};y,e:=val(1);if e!=nil{return fmt.Errorf("line %d: %w",ins.line,e)}
			var z uint32;switch ins.op{case "ADD","ADDI":z=y+x;case "SUB","SUBI":z=y-x;case "AND":z=y&x;case "OR":z=y|x;case "EOR":z=y^x}
			if e=c.writeOperand(a[1],z);e!=nil{return fmt.Errorf("line %d: %w",ins.line,e)};c.setNZ(z)
		case "CMP","CMPI":
			if err:=need(2);err!=nil{return err};x,e:=val(0);if e!=nil{return fmt.Errorf("line %d: %w",ins.line,e)};y,e:=val(1);if e!=nil{return fmt.Errorf("line %d: %w",ins.line,e)};c.setNZ(y-x)
		case "TST":
			if err:=need(1);err!=nil{return err};v,e:=val(0);if e!=nil{return fmt.Errorf("line %d: %w",ins.line,e)};c.setNZ(v)
		case "CLR","NEG","NOT":
			if err:=need(1);err!=nil{return err};v,e:=val(0);if e!=nil{return fmt.Errorf("line %d: %w",ins.line,e)};if ins.op=="CLR"{v=0}else if ins.op=="NEG"{v=0-v}else{v=^v};if e=c.writeOperand(a[0],v);e!=nil{return fmt.Errorf("line %d: %w",ins.line,e)};c.setNZ(v)
		case "BRA","BEQ","BNE","BGT","BGE","BLT","BLE","BCC","BCS":
			if err:=need(1);err!=nil{return err};if c.condition(ins.op){target,ok:=labels[strings.ToLower(a[0])];if !ok{return fmt.Errorf("line %d: unknown branch label %q",ins.line,a[0])};c.PC=target}
		case "JMP", "JSR":
			if err := need(1); err != nil { return err }
			target, ok := labels[strings.ToLower(a[0])]
			if !ok { return fmt.Errorf("line %d: unknown jump label %q", ins.line, a[0]) }
			if ins.op == "JSR" {
				if c.A[7] < 4 { return fmt.Errorf("line %d: stack overflow on JSR", ins.line) }
				c.A[7] -= 4
				c.writeLong(c.A[7], uint32(c.PC))
			}
			c.PC = target
			if err:=need(1);err!=nil{return err};target,ok:=labels[strings.ToLower(a[0])];if !ok{return fmt.Errorf("line %d: unknown jump label %q",ins.line,a[0])};c.PC=target
		case "DBRA":
			if err:=need(2);err!=nil{return err};if len(a[0])!=2||a[0][0]!='D'{return fmt.Errorf("line %d: DBRA expects a data register",ins.line)};n:=a[0][1]-'0';c.D[n]=(c.D[n]&0xffff0000)|((c.D[n]-1)&0xffff);if c.D[n]&0xffff!=0xffff{target,ok:=labels[strings.ToLower(a[1])];if !ok{return fmt.Errorf("line %d: unknown branch label %q",ins.line,a[1])};c.PC=target}
		default:return fmt.Errorf("line %d: unsupported 68000 instruction %s",ins.line,ins.op)
		}
	}
	for i:=0;i<8;i++{fmt.Fprintf(out,"D%d = 0x%08X (%d)\n",i,c.D[i],int32(c.D[i]))}
	for i:=0;i<8;i++{fmt.Fprintf(out,"A%d = 0x%08X\n",i,c.A[i])}
	fmt.Fprintf(out,"PC = %d\nSR = 0x%04X\nInstructions = %d\n",c.PC,c.SR,c.steps)
	return out.Flush()
}

func runM68kFile(path string) error {
	data,err:=os.ReadFile(path);if err!=nil{return err}
	return runM68k(string(data),bufio.NewWriter(os.Stdout))
}
