package main

import (
	"fmt"
	"strings"
)

// IRType is a target-independent type in ENGCODE's compiler intermediate
// representation. Pointer widths are deliberately target-dependent and are
// resolved by the selected backend, not by the source parser.
type IRType string

const (
	IRVoid    IRType = "void"
	IRBool    IRType = "bool"
	IRI8      IRType = "i8"
	IRI16     IRType = "i16"
	IRI32     IRType = "i32"
	IRI64     IRType = "i64"
	IRU8      IRType = "u8"
	IRU16     IRType = "u16"
	IRU32     IRType = "u32"
	IRU64     IRType = "u64"
	IRF32     IRType = "f32"
	IRF64     IRType = "f64"
	IRPointer IRType = "pointer"
	IRText    IRType = "text"
)

// IRTarget describes the execution environment, not a different language.
type IRTarget string

const (
	TargetNative  IRTarget = "native"
	TargetSystem  IRTarget = "system"
	TargetWeb     IRTarget = "web"
	TargetGame    IRTarget = "game"
	TargetBackend IRTarget = "backend"
	TargetAI      IRTarget = "ai"
)

type IRModule struct {
	Name      string
	Target    IRTarget
	Functions []IRFunction
}

type IRFunction struct {
	Name       string
	Parameters []IRParameter
	Returns    IRType
	Blocks     []IRBlock
}

type IRParameter struct {
	Name string
	Type IRType
}

type IRBlock struct {
	Name         string
	Instructions []IRInstruction
}

type IRInstruction struct {
	// Result is empty for instructions which do not produce a value.
	Result string
	Op     string
	Type   IRType
	Args   []string
}

// VerifyIR checks structural and type invariants before a backend sees a
// module. It intentionally does not emit machine code or claim that a target
// backend exists.
func VerifyIR(m IRModule) error {
	if strings.TrimSpace(m.Name) == "" {
		return fmt.Errorf("IR module name cannot be empty")
	}
	switch m.Target {
	case TargetNative, TargetSystem, TargetWeb, TargetGame, TargetBackend, TargetAI:
	default:
		return fmt.Errorf("unsupported IR target %q", m.Target)
	}
	functions := map[string]bool{}
	for _, fn := range m.Functions {
		if !validENGName(fn.Name) {
			return fmt.Errorf("invalid IR function name %q", fn.Name)
		}
		if functions[fn.Name] {
			return fmt.Errorf("duplicate IR function %q", fn.Name)
		}
		functions[fn.Name] = true
		if !validIRType(fn.Returns) {
			return fmt.Errorf("function %s has invalid return type %q", fn.Name, fn.Returns)
		}
		values := map[string]IRType{}
		params := map[string]bool{}
		for _, p := range fn.Parameters {
			if !validENGName(p.Name) || !validIRType(p.Type) || p.Type == IRVoid {
				return fmt.Errorf("function %s has invalid parameter %q", fn.Name, p.Name)
			}
			if params[p.Name] {
				return fmt.Errorf("function %s has duplicate parameter %q", fn.Name, p.Name)
			}
			params[p.Name] = true
			values[p.Name] = p.Type
		}
		blocks := map[string]bool{}
		controlDepth := 0
		branchStack := []bool{}
		for _, block := range fn.Blocks {
			if !validENGName(block.Name) || blocks[block.Name] {
				return fmt.Errorf("function %s has invalid or duplicate block %q", fn.Name, block.Name)
			}
			blocks[block.Name] = true
			terminated := false
			for i, ins := range block.Instructions {
				if terminated {
					return fmt.Errorf("function %s block %s has instruction after terminator", fn.Name, block.Name)
				}
				switch ins.Op {
				case "effect":
					if ins.Result != "" || ins.Type != IRVoid || len(ins.Args) < 1 {
						return fmt.Errorf("function %s block %s has invalid effect instruction", fn.Name, block.Name)
					}
					switch ins.Args[0] {
					case "if-start":
						controlDepth++
						branchStack = append(branchStack, false)
					case "if-else":
						if controlDepth == 0 || branchStack[len(branchStack)-1] { return fmt.Errorf("unmatched or duplicate if-else") }
						branchStack[len(branchStack)-1] = true
					case "if-end", "repeat-end":
						if controlDepth == 0 { return fmt.Errorf("unmatched control-flow end %q", ins.Args[0]) }
						controlDepth--
						if ins.Args[0] == "if-end" && branchStack[len(branchStack)-1] { return fmt.Errorf("if-end closes a repeat region") }
						if ins.Args[0] == "repeat-end" && !branchStack[len(branchStack)-1] { return fmt.Errorf("repeat-end closes an if region") }
						branchStack = branchStack[:len(branchStack)-1]
					case "repeat-start":
						controlDepth++
						branchStack = append(branchStack, true)
					case "say", "ask":
						if len(ins.Args) != 2 { return fmt.Errorf("effect %s expects one payload", ins.Args[0]) }
					case "answer", "if-start", "if-else", "if-end", "repeat-end":
						if len(ins.Args) != 1 { return fmt.Errorf("effect %s has unexpected payload", ins.Args[0]) }
					case "repeat-start":
						if len(ins.Args) != 2 { return fmt.Errorf("repeat-start expects a count") }
						if _, err := fmt.Sscanf(ins.Args[1], "%d", new(int)); err != nil { return fmt.Errorf("repeat-start has invalid count") }
					default:
						return fmt.Errorf("unknown effect %q", ins.Args[0])
					}
				case "const":
					if !validENGName(ins.Result) || !isScalarIRType(ins.Type) || len(ins.Args) != 1 {
						return fmt.Errorf("function %s block %s has invalid const instruction", fn.Name, block.Name)
					}
				case "add", "sub", "mul":
					if !validENGName(ins.Result) || !isIntegerIRType(ins.Type) || len(ins.Args) != 2 {
						return fmt.Errorf("function %s block %s has invalid %s instruction", fn.Name, block.Name, ins.Op)
					}
					for _, arg := range ins.Args {
						if values[arg] != ins.Type {
							return fmt.Errorf("function %s: %s expects %s operand %q", fn.Name, ins.Op, ins.Type, arg)
						}
					}
				case "load":
					if !validENGName(ins.Result) || ins.Type == IRVoid || !validIRType(ins.Type) || len(ins.Args) != 1 || values[ins.Args[0]] != IRPointer {
						return fmt.Errorf("function %s block %s has invalid load instruction", fn.Name, block.Name)
					}
				case "store":
					if len(ins.Args) != 2 || values[ins.Args[0]] != IRPointer || values[ins.Args[1]] == "" {
						return fmt.Errorf("function %s block %s has invalid store instruction", fn.Name, block.Name)
					}
				case "call":
					if !validENGName(ins.Result) || len(ins.Args) < 1 || !validIRType(ins.Type) {
						return fmt.Errorf("function %s block %s has invalid call instruction", fn.Name, block.Name)
					}
				case "return":
					if ins.Result != "" || len(ins.Args) > 1 {
						return fmt.Errorf("function %s block %s has invalid return instruction", fn.Name, block.Name)
					}
					if fn.Returns == IRVoid && len(ins.Args) != 0 {
						return fmt.Errorf("function %s returns a value from void function", fn.Name)
					}
					if fn.Returns != IRVoid && (len(ins.Args) != 1 || values[ins.Args[0]] != fn.Returns) {
						return fmt.Errorf("function %s return type mismatch: expected %s", fn.Name, fn.Returns)
					}
					terminated = true
				default:
					return fmt.Errorf("function %s block %s has unknown IR operation %q", fn.Name, block.Name, ins.Op)
				}
				if ins.Result != "" {
					if _, exists := values[ins.Result]; exists {
						return fmt.Errorf("function %s defines SSA value %q more than once", fn.Name, ins.Result)
					}
					values[ins.Result] = ins.Type
				}
				if i == len(block.Instructions)-1 && !terminated {
					return fmt.Errorf("function %s block %s is missing a terminator", fn.Name, block.Name)
				}
			}
			if len(block.Instructions) == 0 {
				return fmt.Errorf("function %s block %s is empty", fn.Name, block.Name)
			}
		}
		if len(fn.Blocks) == 0 {
			return fmt.Errorf("function %s has no basic blocks", fn.Name)
		}
		if controlDepth != 0 { return fmt.Errorf("function %s has unclosed control-flow region", fn.Name) }
	}
	return nil
}

func validIRType(t IRType) bool {
	switch t {
	case IRVoid, IRBool, IRI8, IRI16, IRI32, IRI64, IRU8, IRU16, IRU32, IRU64, IRF32, IRF64, IRPointer, IRText:
		return true
	default:
		return false
	}
}

func isIntegerIRType(t IRType) bool {
	switch t {
	case IRI8, IRI16, IRI32, IRI64, IRU8, IRU16, IRU32, IRU64:
		return true
	default:
		return false
	}
}

func isScalarIRType(t IRType) bool {
	return t != IRVoid && validIRType(t)
}
