package main

import (
	"fmt"
	"path/filepath"
	"strconv"
	"strings"
)

// parseSourceIR is the single front-end entry used by check, run, and native
// build. Source expansion and declaration processing happen before parsing;
// every successful parse is lowered and verified before a backend is invoked.
func parseSourceIR(path string, target IRTarget) (IRModule, error) {
	loaded, err := loadENGSource(path, map[string]bool{})
	if err != nil { return IRModule{}, err }
	loaded, err = expandENGDeclarations(loaded)
	if err != nil { return IRModule{}, err }
	loaded = normalizeEnglishVocabulary(loaded)
	loaded, err = expandGeneratedWordCommands(loaded)
	if err != nil { return IRModule{}, err }
	p := parser{lines: strings.Split(loaded, "\n")}
	ast, err := p.block("")
	if err != nil { return IRModule{}, err }
	moduleName := strings.TrimSuffix(filepath.Base(path), filepath.Ext(path))
    typed, err := BuildTypedAST(moduleName, target, ast)
    if err != nil { return IRModule{}, fmt.Errorf("ENGCODE semantic analysis: %w", err) }
    module := IRModule{Name: typed.Name, Target: typed.Target}
    fn := IRFunction{Name: "main", Returns: IRVoid}
    block := IRBlock{Name: "entry"}
    if err := lowerTypedAST(typed.Nodes, &block.Instructions); err != nil { return IRModule{}, err }
	block.Instructions = append(block.Instructions, IRInstruction{Op:"return"})
	fn.Blocks = []IRBlock{block}
	module.Functions = []IRFunction{fn}
	if err := VerifyIR(module); err != nil { return IRModule{}, fmt.Errorf("ENGCODE IR verification: %w", err) }
	return module, nil
}

func lowerStatementsToIR(stmts []statement, out *[]IRInstruction) error {
	for _, s := range stmts {
		switch s.kind {
		case "say":
			*out = append(*out, IRInstruction{Op:"effect", Type:IRVoid, Args:[]string{"say",s.text}})
		case "ask":
			*out = append(*out, IRInstruction{Op:"effect", Type:IRVoid, Args:[]string{"ask",s.text}})
		case "answer":
			*out = append(*out, IRInstruction{Op:"effect", Type:IRVoid, Args:[]string{"answer"}})
		case "api":
			*out = append(*out, IRInstruction{Op:"effect", Type:IRVoid, Args:[]string{"http-request",s.method,s.url,s.body,s.tokenEnv}})
		case "repeat":
			*out = append(*out, IRInstruction{Op:"effect", Type:IRVoid, Args:[]string{"repeat-start",strconv.Itoa(s.count)}})
			if err:=lowerStatementsToIR(s.yes,out);err!=nil{return err}
			*out = append(*out, IRInstruction{Op:"effect", Type:IRVoid, Args:[]string{"repeat-end"}})
		case "if":
			*out = append(*out, IRInstruction{Op:"effect", Type:IRVoid, Args:[]string{"if-start"}})
			if err:=lowerStatementsToIR(s.yes,out);err!=nil{return err}
			if len(s.no)>0 {
				*out = append(*out, IRInstruction{Op:"effect", Type:IRVoid, Args:[]string{"if-else"}})
				if err:=lowerStatementsToIR(s.no,out);err!=nil{return err}
			}
			*out = append(*out, IRInstruction{Op:"effect", Type:IRVoid, Args:[]string{"if-end"}})
		default:
			return fmt.Errorf("cannot lower statement kind %q to ENGCODE IR",s.kind)
		}
	}
	return nil
}

// statementsFromIR is the initial reference backend adapter. It reconstructs
// the executable statement tree exclusively from verified IR instructions;
// code generation and interpretation no longer consume the parser AST.
func statementsFromIR(module IRModule) ([]statement,error) {
	if err:=VerifyIR(module);err!=nil{return nil,err}
	if len(module.Functions)!=1 || module.Functions[0].Name!="main" || len(module.Functions[0].Blocks)!=1 {
		return nil,fmt.Errorf("reference backend expects one main function and one entry block")
	}
	ins:=module.Functions[0].Blocks[0].Instructions
	at:=0
	var parse func(stop map[string]bool)([]statement,string,error)
	parse=func(stop map[string]bool)([]statement,string,error) {
		var out []statement
		for at<len(ins) {
			cur:=ins[at];at++
			if cur.Op=="return" { return out,"return",nil }
			if cur.Op!="effect" || len(cur.Args)==0 { return nil,"",fmt.Errorf("unexpected IR instruction %q",cur.Op) }
			kind:=cur.Args[0]
			if stop[kind] { return out,kind,nil }
			switch kind {
			case "say": out=append(out,statement{kind:"say",text:cur.Args[1],line:at})
			case "ask": out=append(out,statement{kind:"ask",text:cur.Args[1],line:at})
			case "answer": out=append(out,statement{kind:"answer",line:at})
			case "http-request":
				if len(cur.Args)!=5 { return nil,"",fmt.Errorf("invalid HTTP request in IR") }
				out=append(out,statement{kind:"api",method:cur.Args[1],url:cur.Args[2],body:cur.Args[3],tokenEnv:cur.Args[4],line:at})
			case "repeat-start":
				count,err:=strconv.Atoi(cur.Args[1]);if err!=nil{return nil,"",err}
				body,end,err:=parse(map[string]bool{"repeat-end":true});if err!=nil{return nil,"",err};if end!="repeat-end"{return nil,"",fmt.Errorf("unterminated repeat in IR")}
				out=append(out,statement{kind:"repeat",count:count,yes:body,line:at})
			case "if-start":
				yes,end,err:=parse(map[string]bool{"if-else":true,"if-end":true});if err!=nil{return nil,"",err}
				var no []statement
				if end=="if-else" { no,end,err=parse(map[string]bool{"if-end":true});if err!=nil{return nil,"",err} }
				if end!="if-end"{return nil,"",fmt.Errorf("unterminated if in IR")}
				out=append(out,statement{kind:"if",yes:yes,no:no,line:at})
			default:return nil,"",fmt.Errorf("unknown IR effect %q",kind)
			}
		}
		return out,"",nil
	}
	out,end,err:=parse(map[string]bool{})
	if err!=nil{return nil,err}
	if end!="return" || at!=len(ins){return nil,fmt.Errorf("IR entry block has no final return")}
	return out,nil
}

 
// lowerTypedAST is the only parser-to-IR route used by the compilation
// pipeline. It consumes semantic nodes, not raw parser statements.
func lowerTypedAST(nodes []TypedNode, out *[]IRInstruction) error {
    for _, n := range nodes {
        switch n.Kind {
        case "say":
            *out = append(*out, IRInstruction{Op:"effect", Type:IRVoid, Args:[]string{"say", n.Text}})
        case "ask":
            *out = append(*out, IRInstruction{Op:"effect", Type:IRVoid, Args:[]string{"ask", n.Text}})
        case "answer":
            *out = append(*out, IRInstruction{Op:"effect", Type:IRVoid, Args:[]string{"answer"}})
        case "api":
            *out = append(*out, IRInstruction{Op:"effect", Type:IRVoid, Args:[]string{"http-request",n.Method,n.Text,n.Body,n.TokenEnv}})
        case "repeat":
            *out = append(*out, IRInstruction{Op:"effect", Type:IRVoid, Args:[]string{"repeat-start", strconv.Itoa(n.Count)}})
            if err := lowerTypedAST(n.Then, out); err != nil { return err }
            *out = append(*out, IRInstruction{Op:"effect", Type:IRVoid, Args:[]string{"repeat-end"}})
        case "if":
            *out = append(*out, IRInstruction{Op:"effect", Type:IRVoid, Args:[]string{"if-start"}})
            if err := lowerTypedAST(n.Then, out); err != nil { return err }
            if len(n.Else) > 0 {
                *out = append(*out, IRInstruction{Op:"effect", Type:IRVoid, Args:[]string{"if-else"}})
                if err := lowerTypedAST(n.Else, out); err != nil { return err }
            }
            *out = append(*out, IRInstruction{Op:"effect", Type:IRVoid, Args:[]string{"if-end"}})
        default:
            return fmt.Errorf("cannot lower typed AST node %q", n.Kind)
        }
    }
    return nil
}
