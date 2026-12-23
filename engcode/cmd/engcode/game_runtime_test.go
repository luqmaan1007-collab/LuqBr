package main

import (
    "errors"
    "testing"
    "time"
)

type testRenderer struct { begins, draws, ends int }
func (r *testRenderer) BeginFrame() error {r.begins++;return nil}
func (r *testRenderer) DrawEntity(GameEntity) error {r.draws++;return nil}
func (r *testRenderer) EndFrame() error {r.ends++;return nil}
type testAudio struct { stopped bool }
func (a *testAudio) Play(string) error{return nil}
func (a *testAudio) StopAll() error{a.stopped=true;return nil}
type testPlatform struct { renderer *testRenderer; audio *testAudio; input GameInput; closed bool }
func (p *testPlatform) PollInput()(GameInput,error){return p.input,nil}
func (p *testPlatform) Render()GameRender{return p.renderer}
func (p *testPlatform) Audio()GameAudio{return p.audio}
func (p *testPlatform) Close()error{p.closed=true;return nil}

func TestGameWorldFixedStepAndEntityLifecycle(t *testing.T){
    w:=NewGameWorld()
    id,err:=w.Spawn(Vec3{},Vec3{X:2});if err!=nil{t.Fatal(err)}
    if err:=w.Step(.5,GameInput{});err!=nil{t.Fatal(err)}
    if w.Tick!=1||w.Entities[0].Position.X!=1{t.Fatalf("unexpected simulation state: %#v",w)}
    if !w.Remove(id)||w.Remove(id){t.Fatal("remove must deactivate an entity exactly once")}
    if err:=w.Step(.5,GameInput{});err!=nil{t.Fatal(err)}
    if w.Entities[0].Position.X!=1{t.Fatal("inactive entity moved")}
}

func TestGameRuntimeFrameAndClose(t *testing.T){
    renderer:=&testRenderer{};audio:=&testAudio{}
    platform:=&testPlatform{renderer:renderer,audio:audio,input:GameInput{Move:Vec3{X:1}}}
    runtime,err:=NewGameRuntime(platform);if err!=nil{t.Fatal(err)}
    if _,err:=runtime.World.Spawn(Vec3{},Vec3{});err!=nil{t.Fatal(err)}
    if err:=runtime.Frame(time.Second/30);err!=nil{t.Fatal(err)}
    if runtime.World.Tick!=2||renderer.begins!=1||renderer.draws!=1||renderer.ends!=1{t.Fatalf("frame was not processed correctly: world=%#v renderer=%#v",runtime.World,renderer)}
    if err:=runtime.Close();err!=nil{t.Fatal(err)}
    if !audio.stopped||!platform.closed{t.Fatal("close did not release platform audio and window")}
}

func TestGameRuntimeRejectsInvalidInputs(t *testing.T){
    p:=&testPlatform{renderer:&testRenderer{},audio:&testAudio{}}
    r,_:=NewGameRuntime(p)
    if _,err:=r.World.Spawn(Vec3{X:0.0/0.0},Vec3{});err==nil{t.Fatal("expected invalid coordinate rejection")}
    if err:=r.Frame(-time.Second);err==nil{t.Fatal("expected negative frame rejection")}
    p.renderer=nil
    if err:=r.Frame(time.Second/60);err==nil{t.Fatal("expected missing renderer error")}
    p.input=GameInput{Move:Vec3{X:1.0/0.0}}
    if err:=r.Frame(time.Second/60);err==nil{t.Fatal("expected invalid input rejection")}
    _=errors.New("keep errors imported for compile-time API check")
}
