package main

import (
	"bytes"
	_ "embed"
	"encoding/json"
	"bufio"
	"fmt"
	"os"
	"os/exec"
	"path/filepath"
	"strconv"
	"strings"
)

type statement struct {
	kind, text string
	count int
	line int
	method, url, body, tokenEnv string
	yes, no []statement
}

type parser struct { lines []string; at int }

func (p *parser) one() (statement, error) {
	raw:=strings.TrimSpace(p.lines[p.at]); line:=p.at+1; p.at++
	lower:=strings.ToLower(raw)
	switch {
	case strings.HasPrefix(lower,"say "):
		arg:=strings.TrimSpace(raw[4:])
		if strings.EqualFold(arg,"the answer"){return statement{kind:"answer",line:line},nil}
		s,err:=strconv.Unquote(arg);if err!=nil{return statement{},fmt.Errorf("line %d: say expects quoted text: %w",line,err)}
		return statement{kind:"say",text:s,line:line},nil
	case strings.HasPrefix(lower,"ask "):
		s,err:=strconv.Unquote(strings.TrimSpace(raw[4:]));if err!=nil{return statement{},fmt.Errorf("line %d: ask expects quoted text: %w",line,err)}
		return statement{kind:"ask",text:s,line:line},nil
	case strings.HasPrefix(lower,"api "):
		method, url, body, tokenEnv, err := parseAPIStatement(raw)
		if err != nil { return statement{}, fmt.Errorf("line %d: %w", line, err) }
		return statement{kind:"api", method:method, url:url, body:body, tokenEnv:tokenEnv, line:line}, nil
	case strings.HasPrefix(lower,"repeat ") && strings.HasSuffix(lower," times"):
		n,err:=strconv.Atoi(strings.TrimSpace(raw[len("repeat "):len(raw)-len(" times")]))
		if err!=nil||n<0||n>1000000{return statement{},fmt.Errorf("line %d: repeat count must be between 0 and 1000000",line)}
		body,err:=p.block("finish repeat");if err!=nil{return statement{},err}
		return statement{kind:"repeat",count:n,yes:body,line:line},nil
	case lower=="if the answer is yes":
		yes,no,err:=p.ifBlock();return statement{kind:"if",yes:yes,no:no,line:line},err
	default:return statement{},fmt.Errorf("line %d: unknown instruction %q",line,raw)
	}
}
func (p *parser) block(end string) ([]statement,error) {
	var out []statement
	for p.at<len(p.lines) {
		raw:=strings.TrimSpace(p.lines[p.at])
		if raw==""||strings.HasPrefix(raw,"#"){p.at++;continue}
		if end!=""&&strings.EqualFold(raw,end){p.at++;return out,nil}
		if strings.EqualFold(raw,"otherwise")||strings.EqualFold(raw,"finish if")||strings.EqualFold(raw,"finish repeat"){return nil,fmt.Errorf("line %d: unexpected %s",p.at+1,raw)}
		s,err:=p.one();if err!=nil{return nil,err};out=append(out,s)
	}
	if end!=""{return nil,fmt.Errorf("missing %s",end)}
	return out,nil
}
func (p *parser) ifBlock() ([]statement,[]statement,error) {
	var yes,no []statement
	target:=&yes
	for p.at<len(p.lines) {
		raw:=strings.TrimSpace(p.lines[p.at])
		if strings.EqualFold(raw,"otherwise") {
			if target==&no{return nil,nil,fmt.Errorf("line %d: duplicate otherwise",p.at+1)}
			target=&no;p.at++;continue
		}
		if strings.EqualFold(raw,"finish if"){p.at++;return yes,no,nil}
		if raw==""||strings.HasPrefix(raw,"#"){p.at++;continue}
		s,err:=p.one();if err!=nil{return nil,nil,err};*target=append(*target,s)
	}
	return nil,nil,fmt.Errorf("missing finish if")
}
func emit(stmts []statement,b *bytes.Buffer,depth int) {
	indent:=strings.Repeat("    ",depth)
	for _,s:=range stmts {
		switch s.kind {
		case "say":fmt.Fprintf(b,"%sprintf(\"%%s\\n\", %s);\n",indent,strconv.Quote(s.text))
		case "answer":fmt.Fprintf(b,"%sprintf(\"%%s\\n\", answer);\n",indent)
		case "ask":fmt.Fprintf(b,"%sprintf(\"%%s\", %s); fflush(stdout); if (!fgets(answer, sizeof(answer), stdin)) answer[0]='\\0'; answer[strcspn(answer,\"\\r\\n\")]=0;\n",indent,strconv.Quote(s.text))
		case "repeat":fmt.Fprintf(b,"%sfor (int eng_i_%d=0; eng_i_%d<%d; ++eng_i_%d) {\n",indent,s.line,s.line,s.count,s.line);emit(s.yes,b,depth+1);fmt.Fprintf(b,"%s}\n",indent)
		case "if":fmt.Fprintf(b,"%sif (eng_yes(answer)) {\n",indent);emit(s.yes,b,depth+1);if len(s.no)>0{fmt.Fprintf(b,"%s} else {\n",indent);emit(s.no,b,depth+1)};fmt.Fprintf(b,"%s}\n",indent)
		}
	}
}
func loadENGSource(path string, stack map[string]bool) (string, error) {
	absolute, err := filepath.Abs(path)
	if err != nil { return "", err }
	absolute = filepath.Clean(absolute)
	if stack[absolute] { return "", fmt.Errorf("ENGCODE module cycle detected at %s", path) }
	data, err := os.ReadFile(absolute)
	if err != nil { return "", err }
	stack[absolute] = true
	defer delete(stack, absolute)
	var expanded strings.Builder
	for lineNo, raw := range strings.Split(string(data), "\n") {
		trimmed := strings.TrimSpace(raw)
		if strings.HasPrefix(strings.ToLower(trimmed), "use package ") {
			spec:=strings.TrimSpace(trimmed[len("use package "):])
			if len(spec)<2||spec[0]!='"'||spec[len(spec)-1]!='"' { return "",fmt.Errorf("%s:%d: use package expects a quoted package name",path,lineNo+1) }
			name:=spec[1:len(spec)-1];if !validPackageName(name) { return "",fmt.Errorf("%s:%d: invalid package name %q",path,lineNo+1,name) }
			root,rootErr:=projectRootFor(absolute);if rootErr!=nil{return "",fmt.Errorf("%s:%d: %w",path,lineNo+1,rootErr)}
			manifest,manifestErr:=readPackageManifest(filepath.Join(root,"engcode.json"));if manifestErr!=nil{return "",manifestErr}
			if _,ok:=manifest.Dependencies[name];!ok{return "",fmt.Errorf("%s:%d: package %q is not declared; run 'engcode pkg add'",path,lineNo+1,name)}
			pkgPath:=filepath.Join(root,".engcode","packages",name,"package.eng")
			included,includeErr:=loadENGSource(pkgPath,stack);if includeErr!=nil{return "",fmt.Errorf("%s:%d: package %q: %w",path,lineNo+1,name,includeErr)}
			expanded.WriteString(included);if !strings.HasSuffix(included,"\n"){expanded.WriteByte('\n')};continue
		}
		if strings.HasPrefix(strings.ToLower(trimmed), "include ") {
			spec := strings.TrimSpace(trimmed[len("include "):])
			if len(spec) < 2 || spec[0] != '"' || spec[len(spec)-1] != '"' {
				return "", fmt.Errorf("%s:%d: include expects a quoted relative module path", path, lineNo+1)
			}
			name := spec[1:len(spec)-1]
			if name == "" { return "", fmt.Errorf("%s:%d: include path cannot be empty", path, lineNo+1) }
			if filepath.IsAbs(name) { return "", fmt.Errorf("%s:%d: absolute module paths are not allowed", path, lineNo+1) }
			included, includeErr := loadENGSource(filepath.Join(filepath.Dir(absolute), name), stack)
			if includeErr != nil { return "", fmt.Errorf("%s:%d: %w", path, lineNo+1, includeErr) }
			expanded.WriteString(included)
			if !strings.HasSuffix(included, "\n") { expanded.WriteByte('\n') }
			continue
		}
		expanded.WriteString(raw)
		expanded.WriteByte('\n')
	}
	return expanded.String(), nil
}

func emitIR(module IRModule,b *bytes.Buffer) error {
	if err:=VerifyIR(module);err!=nil{return err}
	if len(module.Functions)!=1||module.Functions[0].Name!="main"||len(module.Functions[0].Blocks)!=1{return fmt.Errorf("C backend currently requires one main function and one block")}
	depth:=0;repeatIDs:=[]int{};nextID:=0
	for _,ins:=range module.Functions[0].Blocks[0].Instructions {
		indent:=strings.Repeat("    ",depth)
		switch ins.Op {
		case "return":
			continue
		case "effect":
			switch ins.Args[0] {
			case "say":fmt.Fprintf(b,"%sprintf(\"%%s\\n\", %s);\n",indent,strconv.Quote(ins.Args[1]))
			case "ask":fmt.Fprintf(b,"%sprintf(\"%%s\", %s); fflush(stdout); if (!fgets(answer, sizeof(answer), stdin)) answer[0]='\\0'; answer[strcspn(answer,\"\\r\\n\")]=0;\n",indent,strconv.Quote(ins.Args[1]))
			case "answer":fmt.Fprintf(b,"%sprintf(\"%%s\\n\", answer);\n",indent)
			case "http-request":
                if len(ins.Args)!=5 { return fmt.Errorf("invalid HTTP request in native IR") }
                fmt.Fprintf(b,"%seng_api(%s,%s,%s,%s);\\n",indent,strconv.Quote(ins.Args[1]),strconv.Quote(ins.Args[2]),strconv.Quote(ins.Args[3]),strconv.Quote(ins.Args[4]))
			case "if-start":fmt.Fprintf(b,"%sif (eng_yes(answer)) {\n",indent);depth++
			case "if-else":depth--;indent=strings.Repeat("    ",depth);fmt.Fprintf(b,"%s} else {\n",indent);depth++
			case "if-end":depth--;fmt.Fprintf(b,"%s}\n",strings.Repeat("    ",depth))
			case "repeat-start":
				id:=nextID;nextID++;repeatIDs=append(repeatIDs,id);fmt.Fprintf(b,"%sfor (int eng_ir_%d=0; eng_ir_%d<%s; ++eng_ir_%d) {\n",indent,id,id,ins.Args[1],id);depth++
			case "repeat-end":
				if len(repeatIDs)==0{return fmt.Errorf("repeat stack underflow")};repeatIDs=repeatIDs[:len(repeatIDs)-1];depth--;fmt.Fprintf(b,"%s}\n",strings.Repeat("    ",depth))
			default:return fmt.Errorf("C backend does not support IR effect %q",ins.Args[0])
			}
		default:return fmt.Errorf("C backend does not support IR operation %q",ins.Op)
		}
	}
	if depth!=0||len(repeatIDs)!=0{return fmt.Errorf("unbalanced IR control flow in C backend")}
	return nil
}

func compile(src,out string) error {
	module,err:=parseSourceIR(src,TargetNative);if err!=nil{return err}
	var c bytes.Buffer
	c.WriteString(`#include <stdio.h>
#include <string.h>
#include <ctype.h>
#include <stdlib.h>
#include <curl/curl.h>
static char answer[4096];
static size_t eng_write(void *p,size_t s,size_t n,void *u){size_t z=s*n;size_t *used=(size_t*)u;if(*used+z>2097152)return 0;fwrite(p,1,z,stdout);*used+=z;return z;}
static void eng_api(const char *method,const char *url,const char *body,const char *token_env){
    CURL *h=curl_easy_init(); if(!h){fprintf(stderr,"ENGCODE API: curl init failed\\n");return;}
    struct curl_slist *headers=NULL; char *token=NULL; size_t used=0;
    curl_easy_setopt(h,CURLOPT_URL,url); curl_easy_setopt(h,CURLOPT_CUSTOMREQUEST,method);
    curl_easy_setopt(h,CURLOPT_FOLLOWLOCATION,1L); curl_easy_setopt(h,CURLOPT_MAXREDIRS,3L);
    curl_easy_setopt(h,CURLOPT_TIMEOUT,20L); curl_easy_setopt(h,CURLOPT_WRITEFUNCTION,eng_write);
    curl_easy_setopt(h,CURLOPT_WRITEDATA,&used);
    headers=curl_slist_append(headers,"Accept: application/json, text/plain, */*");
    if(body&&body[0]){headers=curl_slist_append(headers,"Content-Type: application/json");curl_easy_setopt(h,CURLOPT_POSTFIELDS,body);}
    if(token_env&&token_env[0]){
        token=getenv(token_env);
        if(!token||!token[0]){fprintf(stderr,"ENGCODE API: missing environment variable %s\\n",token_env);curl_slist_free_all(headers);curl_easy_cleanup(h);return;}
        size_t z=strlen(token)+23; char *auth=(char*)malloc(z);
        snprintf(auth,z,"Authorization: Bearer %s",token); headers=curl_slist_append(headers,auth); free(auth);
    }
    curl_easy_setopt(h,CURLOPT_HTTPHEADER,headers);
    CURLcode rc=curl_easy_perform(h); long status=0; curl_easy_getinfo(h,CURLINFO_RESPONSE_CODE,&status);
    if(rc!=CURLE_OK)fprintf(stderr,"\\nENGCODE API error: %s\\n",curl_easy_strerror(rc));
    else fprintf(stdout,"\\nHTTP %ld\\n",status);
    curl_slist_free_all(headers); curl_easy_cleanup(h);
}
static int eng_yes(const char *s){while(*s && isspace((unsigned char)*s))s++;return tolower((unsigned char)s[0])=='y' && tolower((unsigned char)s[1])=='e' && tolower((unsigned char)s[2])=='s';}
int main(void){
`)

	if err=emitIR(module,&c);err!=nil{return fmt.Errorf("native IR backend: %w",err)}
	c.WriteString("    return 0;\n}\n")
	if err=os.MkdirAll(filepath.Dir(out),0755);err!=nil{return err}
	tmp:=out+".engcode.c";if err=os.WriteFile(tmp,c.Bytes(),0644);err!=nil{return err}
	cc:=os.Getenv("CC");if cc==""{cc="cc"}
	curlCFlags:=strings.Fields(os.Getenv("CURL_CFLAGS"))
    curlLibs:=strings.Fields(os.Getenv("CURL_LIBS"))
    if len(curlLibs)==0 { curlLibs=[]string{"-lcurl"} }
    args:=[]string{"-std=c11","-O2","-Wall","-Wextra"}
    args=append(args,curlCFlags...)
    args=append(args,tmp,"-o",out)
    args=append(args,curlLibs...)
    cmd:=exec.Command(cc,args...);cmd.Stdout=os.Stdout;cmd.Stderr=os.Stderr
	if err=cmd.Run();err!=nil{return fmt.Errorf("native compilation failed: %w",err)}
	return os.Remove(tmp)
}
func runStatements(stmts []statement, in *bufio.Reader, out *os.File, answer *string) error {
	for _, s := range stmts {
		switch s.kind {
		case "say":
			if _, err := fmt.Fprintln(out, s.text); err != nil { return err }
		case "answer":
			if _, err := fmt.Fprintln(out, *answer); err != nil { return err }
		case "api":
			response, err := executeAPIRequest(s.method, s.url, s.body, s.tokenEnv)
			if err != nil { return fmt.Errorf("line %d: API request: %w", s.line, err) }
			if _, err := fmt.Fprintln(out, response); err != nil { return err }
		case "ask":
			if _, err := fmt.Fprint(out, s.text); err != nil { return err }
			line, err := in.ReadString('\n')
			if err != nil && len(line) == 0 { return fmt.Errorf("line %d: reading answer: %w", s.line, err) }
			*answer = strings.TrimRight(line, "\r\n")
		case "repeat":
			for i := 0; i < s.count; i++ {
				if err := runStatements(s.yes, in, out, answer); err != nil { return err }
			}
		case "if":
			if strings.EqualFold(strings.TrimSpace(*answer), "yes") || strings.HasPrefix(strings.ToLower(strings.TrimSpace(*answer)), "yes ") {
				if err := runStatements(s.yes, in, out, answer); err != nil { return err }
			} else if err := runStatements(s.no, in, out, answer); err != nil { return err }
		}
	}
	return nil
}

func runSource(source string) error {
	module, err := parseSourceIR(source,TargetNative)
	if err != nil { return err }
	ast, err := statementsFromIR(module)
	if err != nil { return err }
	reader := bufio.NewReader(os.Stdin)
	answer := ""
	return runStatements(ast, reader, os.Stdout, &answer)
}

type libraryEntry struct {
	Name string `json:"name"`
	Area string `json:"area"`
	Targets []string `json:"targets"`
	Role string `json:"role"`
	Status string `json:"status"`
}

//go:embed libraries.json
var libraryCatalog []byte

func listLibraries() error {
	var entries []libraryEntry
	if err := json.Unmarshal(libraryCatalog, &entries); err != nil { return fmt.Errorf("read library catalog: %w", err) }
	fmt.Println("ENGCODE library catalog")
	fmt.Println("Status: catalog entries are not the same as implemented compiler bindings.")
	for _, entry := range entries {
		fmt.Printf("%-14s %-10s %-13s %s\\n", entry.Name, entry.Area, entry.Status, strings.Join(entry.Targets, ","))
	}
	return nil
}

func main() {
	if len(os.Args)>=2 && os.Args[1]=="pkg" {
		if err:=packageCommand(os.Args[2:]);err!=nil { fmt.Fprintln(os.Stderr,"ENGCODE packages:",err);os.Exit(1) }
		return
	}
	if len(os.Args)==2 && os.Args[1]=="libs" {
		if err:=listLibraries(); err!=nil { fmt.Fprintln(os.Stderr,"ENGCODE:",err); os.Exit(1) }
		return
	}
	if len(os.Args)<3{fmt.Fprintln(os.Stderr,"ENGCODE — English-first programming\nUsage: engcode libs | engcode pkg init|add|install|list | engcode run <file.eng> | engcode build <file.eng> [-o program] | engcode check <file.eng> | engcode web build <file.eng> [-o directory]");os.Exit(2)}
	if os.Args[1]=="web" { if len(os.Args)<4 || os.Args[2]!="build" { fmt.Fprintln(os.Stderr,"usage: engcode web build <file.eng> [-o directory]");os.Exit(2) }; out:="site"; for i:=4;i<len(os.Args);i++ { if os.Args[i]=="-o" && i+1<len(os.Args) { out=os.Args[i+1];i++ } else { fmt.Fprintln(os.Stderr,"unexpected argument:",os.Args[i]);os.Exit(2) } }; if err:=buildWeb(os.Args[3],out);err!=nil {fmt.Fprintln(os.Stderr,"ENGCODE web:",err);os.Exit(1)};fmt.Println("Built ENGCODE web project:",out);return }
	switch os.Args[1] {
	case "run":
		if len(os.Args)!=3 { fmt.Fprintln(os.Stderr,"run requires one .eng file"); os.Exit(2) }
		if err:=runSource(os.Args[2]); err!=nil { fmt.Fprintln(os.Stderr,"ENGCODE runtime:",err); os.Exit(1) }
	case "build":
		out:="program";source:=""
		for i:=2;i<len(os.Args);i++{if os.Args[i]=="-o"&&i+1<len(os.Args){out=os.Args[i+1];i++}else if source==""{source=os.Args[i]}else{fmt.Fprintln(os.Stderr,"unexpected argument:",os.Args[i]);os.Exit(2)}}
		if source==""{fmt.Fprintln(os.Stderr,"build requires one .eng file");os.Exit(2)}
		if err:=compile(source,out);err!=nil{fmt.Fprintln(os.Stderr,"ENGCODE:",err);os.Exit(1)}
		fmt.Println("Built native executable:",out)
	case "check":
		var err error
		if len(os.Args)!=3{fmt.Fprintln(os.Stderr,"check requires one .eng file");os.Exit(2)}
		if sourceBytes, readErr := os.ReadFile(os.Args[2]); readErr == nil && strings.Contains(string(sourceBytes), "game first person horror") { tmp, mkErr := os.MkdirTemp("", "engcode-horror-check-"); if mkErr != nil { fmt.Fprintln(os.Stderr, "ENGCODE:", mkErr); os.Exit(1) }; defer os.RemoveAll(tmp); err = buildHorrorWeb(os.Args[2], filepath.Join(tmp, "site")) } else { _, err = parseSourceIR(os.Args[2],TargetNative) }
		if err!=nil{fmt.Fprintln(os.Stderr,"ENGCODE:",err);os.Exit(1)}
		fmt.Println("ENGCODE source is valid.")
	default:fmt.Fprintln(os.Stderr,"unknown command:",os.Args[1]);os.Exit(2)
	}
}
