package main

import (
    "errors"
    "fmt"
    "math"
	"reflect"
    "time"
)

// Vec3 is the platform-independent vector used by the ENGCODE game runtime.
type Vec3 struct { X, Y, Z float64 }

func (v Vec3) Add(b Vec3) Vec3 { return Vec3{v.X+b.X,v.Y+b.Y,v.Z+b.Z} }
func (v Vec3) Scale(s float64) Vec3 { return Vec3{v.X*s,v.Y*s,v.Z*s} }
func (v Vec3) Finite() bool { return !math.IsNaN(v.X)&&!math.IsNaN(v.Y)&&!math.IsNaN(v.Z)&&!math.IsInf(v.X,0)&&!math.IsInf(v.Y,0)&&!math.IsInf(v.Z,0) }

// GameEntity is a stable-ID runtime object. Rendering and platform handles
// are intentionally kept behind interfaces so the simulation remains portable.
type GameEntity struct {
    ID uint64
    Position Vec3
    Velocity Vec3
    Active bool
}

type GameInput struct {
    Move Vec3
    Actions map[string]bool
}

type GameRender interface {
    BeginFrame() error
    DrawEntity(GameEntity) error
    EndFrame() error
}

type GameAudio interface {
    Play(name string) error
    StopAll() error
}

type GamePlatform interface {
    PollInput() (GameInput,error)
    Render() GameRender
    Audio() GameAudio
    Close() error
}

type GameUpdate func(*GameWorld, float64, GameInput) error

type GameWorld struct {
    Entities []GameEntity
    Tick uint64
    Elapsed time.Duration
    nextID uint64
}

func NewGameWorld() *GameWorld { return &GameWorld{nextID:1} }

func (w *GameWorld) Spawn(position, velocity Vec3) (uint64,error) {
    if !position.Finite()||!velocity.Finite(){return 0,errors.New("game entity coordinates must be finite")}
    id:=w.nextID;w.nextID++
    w.Entities=append(w.Entities,GameEntity{ID:id,Position:position,Velocity:velocity,Active:true})
    return id,nil
}

func (w *GameWorld) Remove(id uint64) bool {
    for i:=range w.Entities { if w.Entities[i].ID==id&&w.Entities[i].Active { w.Entities[i].Active=false;return true } }
    return false
}

func (w *GameWorld) Step(dt float64, input GameInput) error {
    if dt<=0||math.IsNaN(dt)||math.IsInf(dt,0){return fmt.Errorf("invalid game delta %v",dt)}
    if !input.Move.Finite(){return errors.New("game input vector must be finite")}
    for i:=range w.Entities {
        e:=&w.Entities[i];if !e.Active {continue}
        e.Position=e.Position.Add(e.Velocity.Add(input.Move).Scale(dt))
        if !e.Position.Finite(){return fmt.Errorf("entity %d produced a non-finite position",e.ID)}
    }
    w.Tick++;w.Elapsed+=time.Duration(dt*float64(time.Second))
    return nil
}

// GameRuntime owns deterministic fixed-step simulation. Platform implementations
// provide window/input/graphics/audio without leaking those APIs into ENGCODE IR.
type GameRuntime struct {
    World *GameWorld
    Platform GamePlatform
    Update GameUpdate
    FixedStep time.Duration
    MaxCatchUp int
}

func NewGameRuntime(platform GamePlatform) (*GameRuntime,error) {
    if platform==nil{return nil,errors.New("game runtime requires a platform")}
    return &GameRuntime{World:NewGameWorld(),Platform:platform,FixedStep:time.Second/60,MaxCatchUp:5},nil
}

func (r *GameRuntime) Frame(delta time.Duration) error {
    if r.World==nil||r.Platform==nil{return errors.New("game runtime is not initialized")}
    if r.FixedStep<=0{return errors.New("fixed step must be positive")}
    if delta<0{return errors.New("frame delta cannot be negative")}
    max:=r.FixedStep*time.Duration(r.MaxCatchUp)
    if r.MaxCatchUp<=0{return errors.New("max catch-up steps must be positive")}
    if delta>max{delta=max}
    input,err:=r.Platform.PollInput();if err!=nil{return fmt.Errorf("poll input: %w",err)}
    for delta>=r.FixedStep {
        if err:=r.World.Step(r.FixedStep.Seconds(),input);err!=nil{return err}
        if r.Update!=nil {if err:=r.Update(r.World,r.FixedStep.Seconds(),input);err!=nil{return fmt.Errorf("game update: %w",err)}}
        delta-=r.FixedStep
    }
    renderer:=r.Platform.Render()
    if renderer==nil || (reflect.ValueOf(renderer).Kind()==reflect.Ptr && reflect.ValueOf(renderer).IsNil()) {return errors.New("platform has no renderer")}
    if err:=renderer.BeginFrame();err!=nil{return fmt.Errorf("begin frame: %w",err)}
    for _,entity:=range r.World.Entities {if entity.Active {if err:=renderer.DrawEntity(entity);err!=nil{return fmt.Errorf("draw entity %d: %w",entity.ID,err)}}}
    if err:=renderer.EndFrame();err!=nil{return fmt.Errorf("end frame: %w",err)}
    return nil
}

func (r *GameRuntime) Close() error {
    if r==nil||r.Platform==nil{return nil}
    if audio:=r.Platform.Audio();audio!=nil {if err:=audio.StopAll();err!=nil{return err}}
    return r.Platform.Close()
}
