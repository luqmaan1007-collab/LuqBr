package m68k

import (
	"encoding/binary"
	"fmt"
)

const AddressSpaceSize = 1 << 24

// Bus models the 24-bit, big-endian address space used by the base 68000.
// It provides checked data access; device mapping and bus timing are not modeled.
type Bus struct { data []byte }

func NewBus() *Bus { return &Bus{data: make([]byte, AddressSpaceSize)} }
func (b *Bus) check(address uint32, size uint32) error {
	if b == nil || uint64(address)+uint64(size) > uint64(len(b.data)) {
		return fmt.Errorf("68000 address out of range: 0x%06X", address)
	}
	if size > 1 && address&1 != 0 { return fmt.Errorf("68000 address error: unaligned %d-byte access at 0x%06X", size, address) }
	return nil
}
func (b *Bus) ReadByte(address uint32) (uint8,error) {
	if err:=b.check(address,1);err!=nil{return 0,err};return b.data[address],nil
}
func (b *Bus) ReadWord(address uint32) (uint16,error) {
	if err:=b.check(address,2);err!=nil{return 0,err};return binary.BigEndian.Uint16(b.data[address:]),nil
}
func (b *Bus) ReadLong(address uint32) (uint32,error) {
	if err:=b.check(address,4);err!=nil{return 0,err};return binary.BigEndian.Uint32(b.data[address:]),nil
}
func (b *Bus) WriteByte(address uint32,value uint8) error {
	if err:=b.check(address,1);err!=nil{return err};b.data[address]=value;return nil
}
func (b *Bus) WriteWord(address uint32,value uint16) error {
	if err:=b.check(address,2);err!=nil{return err};binary.BigEndian.PutUint16(b.data[address:],value);return nil
}
func (b *Bus) WriteLong(address uint32,value uint32) error {
	if err:=b.check(address,4);err!=nil{return err};binary.BigEndian.PutUint32(b.data[address:],value);return nil
}
