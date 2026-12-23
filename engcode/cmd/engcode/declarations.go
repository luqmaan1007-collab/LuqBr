package main

import (
	"fmt"
	"strings"
)

func validENGName(name string) bool {
	if name=="" || !((name[0]>='A'&&name[0]<='Z')||(name[0]>='a'&&name[0]<='z')||name[0]=='_') { return false }
	for i:=1;i<len(name);i++ { ch:=name[i]; if !((ch>='A'&&ch<='Z')||(ch>='a'&&ch<='z')||(ch>='0'&&ch<='9')||ch=='_') { return false } }
	return true
}

func expandENGDeclarations(source string) (string,error) {
	lines:=strings.Split(source,"\n")
	functions:=map[string][]string{}
	types:=map[string]bool{}
	var executable []string
	for i:=0;i<len(lines);i++ {
		line:=strings.TrimSpace(lines[i])
		lower:=strings.ToLower(line)
		if strings.HasPrefix(lower,"function ") {
			name:=strings.TrimSpace(line[len("function "):])
			if !validENGName(name) { return "",fmt.Errorf("line %d: invalid function name %q",i+1,name) }
			if _,exists:=functions[name];exists { return "",fmt.Errorf("line %d: duplicate function %q",i+1,name) }
			var body []string
			start:=i+1
			i++
			for ;i<len(lines)&&!strings.EqualFold(strings.TrimSpace(lines[i]),"finish function");i++ {
				if strings.HasPrefix(strings.ToLower(strings.TrimSpace(lines[i])),"function ") { return "",fmt.Errorf("line %d: nested function declarations are not allowed",i+1) }
				body=append(body,lines[i])
			}
			if i>=len(lines) { return "",fmt.Errorf("line %d: missing finish function",start) }
			functions[name]=body
			continue
		}
		if strings.HasPrefix(lower,"type ") {
			name:=strings.TrimSpace(line[len("type "):])
			if !validENGName(name) { return "",fmt.Errorf("line %d: invalid type name %q",i+1,name) }
			if types[name] { return "",fmt.Errorf("line %d: duplicate type %q",i+1,name) }
			types[name]=true
			fields:=map[string]bool{}
			i++
			for ;i<len(lines)&&!strings.EqualFold(strings.TrimSpace(lines[i]),"finish type");i++ {
				fieldLine:=strings.TrimSpace(lines[i]); if fieldLine==""||strings.HasPrefix(fieldLine,"#"){continue}
				words:=strings.Fields(fieldLine)
				if len(words)!=3||strings.ToLower(words[0])!="field"||!validENGName(words[1]) { return "",fmt.Errorf("line %d: expected field <name> <text|number|boolean>",i+1) }
				kind:=strings.ToLower(words[2]); if kind!="text"&&kind!="number"&&kind!="boolean" { return "",fmt.Errorf("line %d: unsupported field type %q",i+1,kind) }
				if fields[words[1]] { return "",fmt.Errorf("line %d: duplicate field %q",i+1,words[1]) };fields[words[1]]=true
			}
			if i>=len(lines) { return "",fmt.Errorf("line %d: missing finish type",i+1) }
			continue
		}
		executable=append(executable,lines[i])
	}
	var expand func([]string,map[string]bool,int)([]string,error)
	expand=func(input []string,stack map[string]bool,depth int)([]string,error) {
		if depth>64 { return nil,fmt.Errorf("ENGCODE procedure expansion depth exceeded (64)") }
		var out []string
		for _,raw:=range input {
			trimmed:=strings.TrimSpace(raw)
			if strings.HasPrefix(strings.ToLower(trimmed),"call ") {
				name:=strings.TrimSpace(trimmed[len("call "):])
				body,ok:=functions[name];if !ok{return nil,fmt.Errorf("unknown ENGCODE procedure %q",name)}
				if stack[name] { return nil,fmt.Errorf("recursive procedure expansion detected at %q",name) }
				stack[name]=true
				expanded,err:=expand(body,stack,depth+1);delete(stack,name);if err!=nil{return nil,err}
				prefix:=raw[:len(raw)-len(strings.TrimLeft(raw," \t"))]
				for _,bodyLine:=range expanded { out=append(out,prefix+bodyLine) }
				continue
			}
			out=append(out,raw)
		}
		return out,nil
	}
	expanded,err:=expand(executable,map[string]bool{},0);if err!=nil{return "",err}
	return strings.Join(expanded,"\n"),nil
}
