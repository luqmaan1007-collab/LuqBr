// Command engcode-display is the minimal native framebuffer desktop for ENGCODE OS.
package main
import("encoding/binary";"fmt";"image/color";"os";"path/filepath";"syscall";"unsafe")
type fbVar struct{XRes,YRes,XVirtual,YVirtual,XOffset,YOffset,BitsPerPixel,Grayscale uint32}
type fbFix struct{ID [16]byte;SmemStart uint64;SmemLen,Type,TypeAux,Visual,XPanStep,YPanStep,YWrapStep,LineLength uint32}
type surface struct{file *os.File;data []byte;width,height,stride,bpp int}
func openFB()(*surface,error){f,e:=os.OpenFile("/dev/fb0",os.O_RDWR,0);if e!=nil{return nil,e};var v fbVar;var z fbFix
_,_,n:=syscall.Syscall(syscall.SYS_IOCTL,f.Fd(),0x4600,uintptr(unsafe.Pointer(&v)));if n!=0{f.Close();return nil,n}
_,_,n=syscall.Syscall(syscall.SYS_IOCTL,f.Fd(),0x4602,uintptr(unsafe.Pointer(&z)));if n!=0{f.Close();return nil,n}
if v.XRes==0||v.YRes==0||(v.BitsPerPixel!=32&&v.BitsPerPixel!=16){f.Close();return nil,fmt.Errorf("unsupported framebuffer mode")}
size:=int(z.LineLength)*int(v.YRes);if size<=0||size>int(z.SmemLen){f.Close();return nil,fmt.Errorf("invalid framebuffer memory layout")}
m,e:=syscall.Mmap(int(f.Fd()),0,size,syscall.PROT_READ|syscall.PROT_WRITE,syscall.MAP_SHARED);if e!=nil{f.Close();return nil,e}
return &surface{f,m,int(v.XRes),int(v.YRes),int(z.LineLength),int(v.BitsPerPixel)},nil}
func(s *surface)close(){_ = syscall.Munmap(s.data);_ = s.file.Close()}
func C(r,g,b uint8)color.RGBA{return color.RGBA{r,g,b,255}}
func(s *surface)pixel(x,y int,c color.RGBA){if x<0||y<0||x>=s.width||y>=s.height{return};o:=y*s.stride+x*(s.bpp/8);if s.bpp==32{s.data[o]=c.B;s.data[o+1]=c.G;s.data[o+2]=c.R;s.data[o+3]=0}else{binary.LittleEndian.PutUint16(s.data[o:],uint16(c.R>>3)<<11|uint16(c.G>>2)<<5|uint16(c.B>>3))}}
func(s *surface)rect(x,y,w,h,r int,c color.RGBA){for yy:=y;yy<y+h;yy++{for xx:=x;xx<x+w;xx++{cx,cy:=0,0;if xx<x+r{cx=x+r-xx}else if xx>=x+w-r{cx=xx-(x+w-r-1)};if yy<y+r{cy=y+r-yy}else if yy>=y+h-r{cy=yy-(y+h-r-1)};if cx==0||cy==0||cx*cx+cy*cy<=r*r{s.pixel(xx,yy,c)}}}}
var font=map[rune][7]byte{'A':{14,17,17,31,17,17,17},'B':{30,17,17,30,17,17,30},'C':{14,17,16,16,16,17,14},'D':{30,17,17,17,17,17,30},'E':{31,16,16,30,16,16,31},'F':{31,16,16,30,16,16,16},'G':{14,17,16,23,17,17,15},'H':{17,17,17,31,17,17,17},'I':{14,4,4,4,4,4,14},'J':{7,2,2,2,18,18,12},'K':{17,18,20,24,20,18,17},'L':{16,16,16,16,16,16,31},'M':{17,27,21,21,17,17,17},'N':{17,25,21,19,17,17,17},'O':{14,17,17,17,17,17,14},'P':{30,17,17,30,16,16,16},'Q':{14,17,17,17,21,18,13},'R':{30,17,17,30,20,18,17},'S':{15,16,16,14,1,1,30},'T':{31,4,4,4,4,4,4},'U':{17,17,17,17,17,17,14},'V':{17,17,17,17,17,10,4},'W':{17,17,17,21,21,21,10},'X':{17,17,10,4,10,17,17},'Y':{17,17,10,4,4,4,4},'Z':{31,1,2,4,8,16,31},'0':{14,17,19,21,25,17,14},'1':{4,12,4,4,4,4,14},'2':{14,17,1,2,4,8,31},'3':{30,1,1,14,1,1,30},'4':{2,6,10,18,31,2,2},'5':{31,16,16,30,1,1,30},'6':{14,16,16,30,17,17,14},'7':{31,1,2,4,8,8,8},'8':{14,17,17,14,17,17,14},'9':{14,17,17,15,1,1,14},':':{0,4,4,0,4,4,0},'-':{0,0,0,31,0,0,0},' ': {0,0,0,0,0,0,0}}
func(s *surface)text(x,y,scale int,t string,c color.RGBA){for _,ch:=range t{if ch>='a'&&ch<='z'{ch-=32};g,ok:=font[ch];if ok{for ry,b:=range g{for rx:=0;rx<5;rx++{if b&(1<<uint(4-rx))!=0{s.rect(x+rx*scale,y+ry*scale,scale,scale,0,c)}}}};x+=6*scale}}
func(s *surface)draw(page int){w,h:=s.width,s.height;for y:=0;y<h;y++{v:=uint8(12+28*y/max(1,h));for x:=0;x<w;x++{s.pixel(x,y,C(8+v/3,15+v/2,34+v))}}
s.rect(w/12,h/10,w*5/6,h*4/5,28,C(24,36,64));s.text(w/12+24,h/10+22,2,"ENGCODE OS",C(240,246,255));s.text(w/12+24,h/10+52,1,"LIQUID GLASS DESKTOP",C(150,185,225))
wx,wy,ww,wh:=w/4,h/3,w/2,h/2;s.rect(wx+5,wy+8,ww,wh,18,C(4,7,15));s.rect(wx,wy,ww,wh,18,C(42,57,84));s.rect(wx+1,wy+1,ww-2,38,16,C(78,105,145))
titles:=[]string{"WELCOME","APP LAUNCHER","SETTINGS","FILE MANAGER","SYSTEM INFO"};s.text(wx+18,wy+14,1,"DESKTOP",C(255,255,255));s.text(wx+22,wy+62,2,titles[page],C(255,255,255))
items:=[][]string{{"ENGCODE OS IS STARTING","NATIVE DISPLAY SERVICE","PRESS 1 LAUNCHER 2 SETTINGS","PRESS 3 FILES 4 SYSTEM INFO"},{"APPLICATIONS","WELCOME ENG","BROWSER OPTIONAL PACKAGE","GAMES ENGB BUNDLES"},{"APPEARANCE","LIQUID GLASS MATERIAL","DISPLAY SCALE","ACCESSIBILITY"},{"HOME","DOCUMENTS","DOWNLOADS","SYSTEM"},{"ARM64 SESSION","FRAMEBUFFER BACKEND","WINDOW SHELL FOUNDATION","ENGCODE APP HOST"}}[page]
for i,t:=range items{s.rect(wx+22,wy+104+i*34,ww-44,27,8,C(65,84,116));s.text(wx+34,wy+113+i*34,1,t,C(225,235,250))}
dw:=min(ww,w-40);dx:=(w-dw)/2;dy:=h-76;s.rect(dx,dy,dw,54,22,C(78,95,125));cols:=[]color.RGBA{C(94,160,235),C(145,120,225),C(90,190,170),C(220,165,90),C(130,150,185)};for i:=0;i<5;i++{s.rect(dx+18+i*(dw-55)/5,dy+10,34,34,10,cols[i])};s.text(16,12,1,"ENGCODE ARM64",C(220,232,250))}
func max(a,b int)int{if a>b{return a};return b};func min(a,b int)int{if a<b{return a};return b}
func main(){s,e:=openFB();if e!=nil{fmt.Fprintln(os.Stderr,"engcode-display:",e);os.Exit(1)};defer s.close();page:=0;s.draw(page);paths,_:=filepath.Glob("/dev/input/event*");if len(paths)==0{fmt.Fprintln(os.Stderr,"display active; no evdev input found");select{}}
f,e:=os.Open(paths[0]);if e!=nil{fmt.Fprintln(os.Stderr,e);select{}};defer f.Close();b:=make([]byte,24)
for{if _,e=f.Read(b);e!=nil{fmt.Fprintln(os.Stderr,e);return};typ:=binary.LittleEndian.Uint16(b[16:18]);code:=binary.LittleEndian.Uint16(b[18:20]);val:=int32(binary.LittleEndian.Uint32(b[20:24]));if typ==1&&val==1{switch code{case 2:page=1;case 3:page=2;case 4:page=3;case 5:page=4;case 1:page=0};s.draw(page)}}}
