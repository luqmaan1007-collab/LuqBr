package m68k

import "testing"

func TestBusBigEndianRoundTrip(t *testing.T) {
	b:=NewBus()
	if err:=b.WriteLong(0x100,0x1234abcd);err!=nil{t.Fatal(err)}
	got,err:=b.ReadLong(0x100);if err!=nil{t.Fatal(err)}
	if got!=0x1234abcd{t.Fatalf("got %08X",got)}
	word,err:=b.ReadWord(0x100);if err!=nil{t.Fatal(err)}
	if word!=0x1234{t.Fatalf("got %04X",word)}
}
func TestBusRejectsOddWordAndLongAddresses(t *testing.T) {
	b:=NewBus()
	if err:=b.WriteWord(3,0x1234);err==nil{t.Fatal("expected address error")}
	if _,err:=b.ReadLong(5);err==nil{t.Fatal("expected address error")}
}
func TestBusRejectsOutOfRange(t *testing.T) {
	b:=NewBus()
	if err:=b.WriteLong(AddressSpaceSize-2,1);err==nil{t.Fatal("expected out-of-range error")}
}
