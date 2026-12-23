package main

import (
	"fmt"
	"os"
	"strconv"

	"github.com/luqmaan1007-collab/LuqBr/engcode/m68k"
)

func main() {
	if len(os.Args)<2 || len(os.Args)>3 { fmt.Fprintln(os.Stderr,"usage: engcode-m68k <program.eng> [max-steps]"); os.Exit(2) }
	data,err:=os.ReadFile(os.Args[1]);if err!=nil{fmt.Fprintln(os.Stderr,err);os.Exit(1)}
	limit:=uint64(100000)
	if len(os.Args)==3 { limit,err=strconv.ParseUint(os.Args[2],10,64);if err!=nil||limit==0{fmt.Fprintln(os.Stderr,"max-steps must be a positive integer");os.Exit(2)} }
	cpu,err:=m68k.Run(string(data),limit);if err!=nil{fmt.Fprintln(os.Stderr,"ENGCODE 68000 runtime:",err);os.Exit(1)}
	fmt.Printf("D0=%08X D1=%08X D2=%08X D3=%08X\n",cpu.D[0],cpu.D[1],cpu.D[2],cpu.D[3])
	fmt.Printf("D4=%08X D5=%08X D6=%08X D7=%08X\n",cpu.D[4],cpu.D[5],cpu.D[6],cpu.D[7])
	fmt.Printf("A0=%08X A1=%08X A2=%08X A3=%08X\n",cpu.A[0],cpu.A[1],cpu.A[2],cpu.A[3])
	fmt.Printf("A4=%08X A5=%08X A6=%08X A7=%08X\n",cpu.A[4],cpu.A[5],cpu.A[6],cpu.A[7])
	fmt.Printf("Z=%t N=%t V=%t C=%t steps=%d stopped=%t\n",cpu.Z,cpu.N,cpu.V,cpu.C,cpu.Steps,cpu.Stopped)
}
