package main

import (
	"bufio"
	"bytes"
	"strings"
	"testing"
)

func TestM68kExecutesArithmeticAndBranches(t *testing.T) {
	source := `MOVEQ #10,D0
MOVEQ #3,D1
ADD.L D1,D0
CMP.L #13,D0
BEQ success
MOVEQ #0,D2
BRA done
success:
MOVEQ #1,D2
done:
STOP
`
	var output bytes.Buffer
	if err := runM68k(source, bufio.NewWriter(&output)); err != nil {
		t.Fatal(err)
	}
	got := output.String()
	if !strings.Contains(got, "D0 = 0x0000000D (13)") || !strings.Contains(got, "D2 = 0x00000001 (1)") {
		t.Fatalf("unexpected 68000 register state:\n%s", got)
	}
}

func TestM68kRejectsUnknownInstruction(t *testing.T) {
	var output bytes.Buffer
	err := runM68k("MAGIC D0\n", bufio.NewWriter(&output))
	if err == nil || !strings.Contains(err.Error(), "unsupported 68000 instruction") {
		t.Fatalf("expected unsupported-instruction diagnostic, got %v", err)
	}
}

func TestM68kJSRAndRTSReturnToCaller(t *testing.T) {
	source := `JSR subroutine
MOVEQ #7,D0
STOP
subroutine:
MOVEQ #99,D0
RTS
`
	var output bytes.Buffer
	if err := runM68k(source, bufio.NewWriter(&output)); err != nil {
		t.Fatal(err)
	}
	if !strings.Contains(output.String(), "D0 = 0x00000007 (7)") {
		t.Fatalf("JSR/RTS did not return to caller:\n%s", output.String())
	}
}
