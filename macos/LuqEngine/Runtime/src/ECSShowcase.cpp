#include "raylib.h"
#include "raymath.h"
#include "luq/ECS.hpp"
#include <algorithm>
#include <cmath>

struct Renderable { Color color{255,255,255,255}; Vector3 size{1,1,1}; };
struct PlayerControl { float speed{4.5f}; float verticalVelocity{}; bool grounded{true}; };

int main() {
    luq::Registry world;
    const auto floor=world.create();
    world.emplace<luq::TransformComponent>(floor,luq::TransformComponent{});
    world.get<luq::TransformComponent>(floor)->local.position={0,-0.65f,0};
    world.get<luq::TransformComponent>(floor)->local.scale={18,0.2f,18};
    world.emplace<Renderable>(floor,Renderable{{58,92,72,255},{18,0.2f,18}});

    const auto player=world.create();
    world.emplace<luq::TransformComponent>(player,luq::TransformComponent{});
    world.get<luq::TransformComponent>(player)->local.position={0,0.15f,0};
    world.emplace<Renderable>(player,Renderable{{65,155,255,255},{0.8f,1.3f,0.8f}});
    world.emplace<PlayerControl>(player,PlayerControl{});

    const auto child=world.create();
    world.emplace<luq::TransformComponent>(child,luq::TransformComponent{});
    world.get<luq::TransformComponent>(child)->local.position={0,0.95f,0};
    world.get<luq::TransformComponent>(child)->local.scale={0.45f,0.45f,0.45f};
    world.emplace<Renderable>(child,Renderable{{255,206,92,255},{0.8f,0.8f,0.8f}});
    world.setParent(child,player);

    luq::SystemScheduler systems;
    systems.add("input-movement",[&](luq::Registry& registry,float dt) {
        auto* transform=registry.get<luq::TransformComponent>(player);
        auto* control=registry.get<PlayerControl>(player);
        if(!transform||!control) return;
        Vector3 move{};
        if(IsKeyDown(KEY_W)||IsKeyDown(KEY_UP)) move.z-=1;
        if(IsKeyDown(KEY_S)||IsKeyDown(KEY_DOWN)) move.z+=1;
        if(IsKeyDown(KEY_A)||IsKeyDown(KEY_LEFT)) move.x-=1;
        if(IsKeyDown(KEY_D)||IsKeyDown(KEY_RIGHT)) move.x+=1;
        const float length=std::sqrt(move.x*move.x+move.z*move.z);
        if(length>0.001f) {
            move.x/=length;
            move.z/=length;
            transform->local.position.x+=move.x*control->speed*dt;
            transform->local.position.z+=move.z*control->speed*dt;
        }
        if(IsKeyPressed(KEY_SPACE)&&control->grounded) {
            control->verticalVelocity=5.0f;
            control->grounded=false;
        }
        control->verticalVelocity-=9.81f*dt;
        transform->local.position.y+=control->verticalVelocity*dt;
        if(transform->local.position.y<0.15f) {
            transform->local.position.y=0.15f;
            control->verticalVelocity=0;
            control->grounded=true;
        }
    });

    SetConfigFlags(FLAG_WINDOW_RESIZABLE|FLAG_MSAA_4X_HINT);
    InitWindow(1280,720,"Lino ECS Playground");
    if(!IsWindowReady()) return 1;
    SetTargetFPS(60);
    Camera3D camera{};
    camera.position={5,5,7};
    camera.target={0,0.5f,0};
    camera.up={0,1,0};
    camera.fovy=55;
    camera.projection=CAMERA_PERSPECTIVE;
    float orbit=0.65f;
    float distance=9.0f;
    while(!WindowShouldClose()) {
        const float dt=std::min(GetFrameTime(),1.0f/30.0f);
        if(IsKeyPressed(KEY_ESCAPE)) break;
        systems.run(world,dt);
        const auto playerWorld=world.worldTransform(player);
        if(IsMouseButtonDown(MOUSE_BUTTON_RIGHT)) orbit-=GetMouseDelta().x*0.004f;
        distance=std::clamp(distance-GetMouseWheelMove()*0.7f,4.0f,20.0f);
        camera.target={playerWorld.position.x,playerWorld.position.y+0.5f,playerWorld.position.z};
        camera.position={camera.target.x+std::sin(orbit)*distance,camera.target.y+distance*0.48f,camera.target.z+std::cos(orbit)*distance};

        BeginDrawing();
        ClearBackground({28,34,45,255});
        BeginMode3D(camera);
        DrawGrid(24,1.0f);
        for(const auto entity:world.entities()) {
            const auto* renderable=world.get<Renderable>(entity);
            if(!renderable) continue;
            const auto transform=world.worldTransform(entity);
            const Vector3 position{transform.position.x,transform.position.y,transform.position.z};
            DrawCubeV(position,renderable->size,renderable->color);
            DrawCubeWiresV(position,renderable->size,{16,22,30,255});
        }
        EndMode3D();
        DrawRectangleGradientV(0,0,GetScreenWidth(),72,{16,22,32,245},{16,22,32,0});
        DrawText("LINO ECS PLAYGROUND",24,18,24,RAYWHITE);
        DrawText("Entity IDs  |  Generational handles  |  Transform hierarchy  |  System scheduler",24,47,13,{160,190,220,255});
        DrawRectangle(18,GetScreenHeight()-54,470,36,{16,22,32,225});
        DrawText("WASD / ARROWS MOVE     SPACE JUMP     RIGHT MOUSE ORBIT     SCROLL ZOOM",28,GetScreenHeight()-42,11,RAYWHITE);
        DrawFPS(GetScreenWidth()-80,GetScreenHeight()-28);
        EndDrawing();
    }
    CloseWindow();
    return 0;
}
