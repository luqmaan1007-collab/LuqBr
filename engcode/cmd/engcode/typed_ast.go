package main

import "fmt"

// TypedNode is the semantic AST consumed by IR lowering. The parser AST keeps
// source syntax; this layer assigns types and validates each statement before
// target-independent IR is produced.
type TypedNode struct {
    Kind string
    Type IRType
    Text string
    Count int
    Line int
    Method string
    Body string
    TokenEnv string
    Then []TypedNode
    Else []TypedNode
}

type TypedModule struct {
    Name string
    Target IRTarget
    Nodes []TypedNode
}

// BuildTypedAST performs semantic analysis over the parsed syntax tree.
// The current language subset has text I/O, boolean answer conditions and
// bounded integer repetition. New expression/type forms are added here before
// they are admitted to IR.
func BuildTypedAST(name string, target IRTarget, statements []statement) (TypedModule, error) {
    if name == "" { name = "program" }
    if target == "" { target = TargetNative }
    if err := validateIRTarget(target); err != nil { return TypedModule{}, err }
    nodes, err := typeStatements(statements)
    if err != nil { return TypedModule{}, err }
    return TypedModule{Name:name, Target:target, Nodes:nodes}, nil
}

func typeStatements(statements []statement) ([]TypedNode, error) {
    nodes := make([]TypedNode, 0, len(statements))
    for _, s := range statements {
        n := TypedNode{Kind:s.kind, Type:IRVoid, Text:s.text, Count:s.count, Line:s.line, Method:s.method, Body:s.body, TokenEnv:s.tokenEnv}
        if s.kind == "api" { n.Text = s.url }
        switch s.kind {
        case "say", "ask", "answer":
            if s.kind != "answer" && s.text == "" {
                return nil, fmt.Errorf("line %d: %s requires a text value", s.line, s.kind)
            }
        case "api":
            if s.method!="GET" && s.method!="POST" && s.method!="PUT" && s.method!="PATCH" && s.method!="DELETE" {
                return nil, fmt.Errorf("line %d: unsupported API method %q", s.line, s.method)
            }
            if s.url=="" { return nil, fmt.Errorf("line %d: API URL cannot be empty", s.line) }
        case "repeat":
            if s.count < 0 || s.count > 1000000 {
                return nil, fmt.Errorf("line %d: repeat count must be between 0 and 1000000", s.line)
            }
            body, err := typeStatements(s.yes); if err != nil { return nil, err }; n.Then = body
        case "if":
            // The existing phrase "if the answer is yes" has a boolean condition.
            n.Type = IRBool
            yes, err := typeStatements(s.yes); if err != nil { return nil, err }
            no, err := typeStatements(s.no); if err != nil { return nil, err }
            n.Then, n.Else = yes, no
        default:
            return nil, fmt.Errorf("line %d: cannot type-check statement kind %q", s.line, s.kind)
        }
        nodes = append(nodes, n)
    }
    return nodes, nil
}

func validateIRTarget(target IRTarget) error {
    switch target {
    case TargetNative, TargetSystem, TargetWeb, TargetGame, TargetBackend, TargetAI:
        return nil
    default:
        return fmt.Errorf("unsupported ENGCODE target %q", target)
    }
}
