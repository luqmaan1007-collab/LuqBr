package m68k

import "testing"

func TestMoveAddCompareBranch(t *testing.T) {
	source:=`MOVE.L #5,D0
MOVE.L #3,D1
ADD.L D1,D0
CMP.L #8,D0
BEQ done
MOVEQ #99,D2
done:
STOP
`
	cpu,err:=Run(source,100);if err!=nil{t.Fatal(err)}
	if cpu.D[0]!=8 {t.Fatalf("D0=%d, want 8",cpu.D[0])}
	if cpu.D[2]!=0 {t.Fatalf("branch did not skip MOVEQ: D2=%d",cpu.D[2])}
	if !cpu.Z||!cpu.Stopped {t.Fatalf("unexpected flags/state: %+v",cpu)}
}

func TestLoopAndInstructionLimit(t *testing.T) {
	source:=`MOVEQ #3,D0
again:
SUBQ.L #1,D0
BNE again
STOP
`
	cpu,err:=Run(source,100);if err!=nil{t.Fatal(err)}
	if cpu.D[0]!=0||!cpu.Z {t.Fatalf("loop result incorrect: %+v",cpu)}
	_,err=Run("again: BRA again",5);if err==nil{t.Fatal("expected instruction limit error")}
}

func TestRejectsUnknownInstruction(t *testing.T) {
	if _,err:=Run("MAGIC D0",20);err==nil{t.Fatal("expected unsupported instruction error")}
}
