#include "luq/Runtime.hpp"
#include <raylib.h>
#include <nlohmann/json.hpp>
#include <algorithm>
#include <cmath>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <string>
#include <vector>

using json = nlohmann::json;

struct GameObject {
    std::string name;
    std::string type;
    std::string mesh;
    Vector3 position{0,0,0};
    Vector3 rotation{0,0,0};
    Vector3 scale{1,1,1};
    Color color{150,170,195,255};
    Model model{};
    bool hasModel=false;
};

static Vector3 readVector(const json& value, Vector3 fallback) {
    if (!value.is_array() || value.size() < 3) return fallback;
    return {value[0].is_number() ? value[0].get<float>() : fallback.x,
            value[1].is_number() ? value[1].get<float>() : fallback.y,
            value[2].is_number() ? value[2].get<float>() : fallback.z};
}

static std::vector<GameObject> loadScene(const std::filesystem::path& project, const std::string& scenePath) {
    std::vector<GameObject> objects;
    const auto file = project / scenePath;
    std::ifstream input(file);
    if (!input) {
        std::cerr << "Could not open scene: " << file.string() << '\n';
        return objects;
    }
    try {
        const auto scene = json::parse(input);
        for (const auto& entry : scene.value("objects", json::array())) {
            GameObject object;
            object.name = entry.value("name", std::string("Object"));
            object.type = entry.value("type", std::string("mesh"));
            object.mesh = entry.value("mesh", std::string("builtin:cube"));
            object.position = readVector(entry.value("position", json::array()), {0,0,0});
            object.rotation = readVector(entry.value("rotation", json::array()), {0,0,0});
            object.scale = readVector(entry.value("scale", json::array()), {1,1,1});
            if (object.type == "trigger") object.color = {255,155,48,255};
            if (object.type == "character") object.color = {45,115,235,255};
            if (!object.mesh.empty() && object.mesh.rfind("builtin:",0) != 0 &&
                object.mesh != "cube" && object.mesh != "sphere" && object.mesh != "cylinder" &&
                object.mesh != "cone" && object.mesh != "torus" && object.mesh != "capsule") {
                const auto asset = project / object.mesh;
                if (std::filesystem::is_regular_file(asset)) {
                    object.model = LoadModel(asset.string().c_str());
                    object.hasModel = IsModelValid(object.model);
                    if (!object.hasModel) std::cerr << "Model import failed: " << asset.string() << '\n';
                }
            }
            objects.push_back(std::move(object));
        }
    } catch (const std::exception& error) {
        std::cerr << "Scene parse failed: " << error.what() << '\n';
    }
    return objects;
}

static void drawCharacter(Vector3 position, float walk, bool moving) {
    const Color shirt{32,92,205,255};
    const Color pants{25,32,49,255};
    const Color skin{194,145,111,255};
    DrawCubeV({position.x,position.y+0.98f,position.z},{0.54f,0.78f,0.30f},shirt);
    DrawSphere({position.x,position.y+1.53f,position.z},0.19f,skin);
    DrawCylinder({position.x,position.y+1.36f,position.z},0.09f,0.09f,0.12f,12,skin);
    const float swing = moving ? std::sin(walk)*0.34f : 0.0f;
    DrawCylinderEx({position.x-0.31f,position.y+1.18f+swing,position.z},
                   {position.x-0.35f,position.y+0.63f+swing,position.z},0.085f,0.065f,10,shirt);
    DrawCylinderEx({position.x+0.31f,position.y+1.18f-swing,position.z},
                   {position.x+0.35f,position.y+0.63f-swing,position.z},0.085f,0.065f,10,shirt);
    DrawCylinderEx({position.x-0.14f,position.y+0.56f-swing,position.z},
                   {position.x-0.15f,position.y+0.12f-swing,position.z},0.11f,0.075f,10,pants);
    DrawCylinderEx({position.x+0.14f,position.y+0.56f+swing,position.z},
                   {position.x+0.15f,position.y+0.12f+swing,position.z},0.11f,0.075f,10,pants);
    DrawSphere({position.x-0.15f,position.y+0.10f-swing,position.z+0.07f},0.10f,BLACK);
    DrawSphere({position.x+0.15f,position.y+0.10f+swing,position.z+0.07f},0.10f,BLACK);
}

static void drawObject(const GameObject& object, Vector3 playerPosition, float walk, bool moving) {
    if (object.type == "camera" || object.type == "directional_light" || object.type == "point_light") return;
    if (object.type == "character") {
        drawCharacter(object.position, walk, moving);
        return;
    }
    if (object.type == "trigger") {
        DrawSphere(object.position, 0.48f, Fade(object.color,0.68f));
        DrawSphereWires(object.position,0.50f,12,12,object.color);
        return;
    }
    if (object.mesh == "builtin:plane" || object.mesh == "plane") {
        DrawPlane(object.position,{40.0f*std::max(object.scale.x,0.1f),40.0f*std::max(object.scale.z,0.1f)},{44,77,59,255});
        return;
    }
    if (object.hasModel) {
        DrawModelEx(object.model,object.position,{0,1,0},object.rotation.y*RAD2DEG,object.scale,WHITE);
        return;
    }
    const Vector3 size{std::max(0.02f,object.scale.x),std::max(0.02f,object.scale.y),std::max(0.02f,object.scale.z)};
    if (object.mesh == "sphere" || object.mesh == "builtin:sphere") {
        DrawSphere(object.position,0.6f*size.x,object.color);
    } else if (object.mesh == "cylinder" || object.mesh == "builtin:cylinder") {
        DrawCylinder(object.position,0.5f*size.x,0.5f*size.x,1.2f*size.y,24,object.color);
    } else if (object.mesh == "cone" || object.mesh == "builtin:cone") {
        DrawCylinder(object.position,0.0f,0.6f*size.x,1.2f*size.y,24,object.color);
    } else if (object.mesh == "torus" || object.mesh == "builtin:torus") {
        {
            const float majorRadius=0.48f*size.x;
            const float minorRadius=0.12f*size.x;
            constexpr int ringSegments=40;
            constexpr int tubeSegments=10;
            for (int ring=0;ring<ringSegments;++ring) {
                const float a0=2.0f*PI*static_cast<float>(ring)/ringSegments;
                const float a1=2.0f*PI*static_cast<float>(ring+1)/ringSegments;
                for (int tube=0;tube<tubeSegments;++tube) {
                    const float b0=2.0f*PI*static_cast<float>(tube)/tubeSegments;
                    const float b1=2.0f*PI*static_cast<float>(tube+1)/tubeSegments;
                    const auto point=[&](float a,float b) {
                        const float radius=majorRadius+minorRadius*std::cos(b);
                        return Vector3{object.position.x+radius*std::cos(a),
                                       object.position.y+minorRadius*std::sin(b),
                                       object.position.z+radius*std::sin(a)};
                    };
                    DrawLine3D(point(a0,b0),point(a1,b0),object.color);
                    DrawLine3D(point(a0,b0),point(a0,b1),object.color);
                }
            }
        }
    } else if (object.mesh == "capsule" || object.mesh == "builtin:capsule") {
        DrawCylinder(object.position,0.32f*size.x,0.32f*size.x,1.0f*size.y,20,object.color);
        DrawSphere({object.position.x,object.position.y+0.5f*size.y,object.position.z},0.32f*size.x,object.color);
        DrawSphere({object.position.x,object.position.y-0.5f*size.y,object.position.z},0.32f*size.x,object.color);
    } else {
        DrawCubeV(object.position,size,object.color);
        DrawCubeWiresV(object.position,size,Fade(BLACK,0.35f));
    }
}

int main(int argc, char** argv) {
    std::filesystem::path project = argc > 1 ? std::filesystem::path(argv[1]) : std::filesystem::current_path();
    if (project.filename() == "project.lino") project = project.parent_path();
    project = std::filesystem::absolute(project);
    const auto manifestPath = project / "project.lino";
    if (!std::filesystem::is_regular_file(manifestPath)) {
        std::cerr << "Lino project manifest not found: " << manifestPath.string() << '\n';
        return 2;
    }

    std::string projectName = project.filename().string();
    std::string entryScene = "Scenes/Main.luqscene";
    try {
        std::ifstream manifestFile(manifestPath);
        const auto manifest = json::parse(manifestFile);
        projectName = manifest.value("name",projectName);
        if (manifest.contains("package") && manifest["package"].is_object())
            entryScene = manifest["package"].value("entryScene",entryScene);
    } catch (const std::exception& error) {
        std::cerr << "Invalid project manifest: " << error.what() << '\n';
        return 2;
    }

    auto objects = loadScene(project,entryScene);
    if (objects.empty()) {
        std::cerr << "The entry scene is empty or could not be loaded: " << entryScene << '\n';
        return 3;
    }

    Vector3 player{0,0.9f,0};
    bool hasPlayer=false;
    for (const auto& object : objects) {
        if (object.type == "character" || object.name == "Player") {
            player = object.position;
            if (player.y < 0.9f) player.y=0.9f;
            hasPlayer=true;
            break;
        }
    }
    if (!hasPlayer) objects.push_back({"Player","character","",player,{0,0,0},{1,1,1},{45,115,235,255},{},false});

    SetConfigFlags(FLAG_WINDOW_RESIZABLE | FLAG_MSAA_4X_HINT);
    InitWindow(1280,720,("Lino Game — "+projectName).c_str());
    if (!IsWindowReady()) return 4;
    SetExitKey(KEY_NULL);
    SetTargetFPS(60);
    Camera3D camera{};
    camera.up={0,1,0};
    camera.fovy=58;
    camera.projection=CAMERA_PERSPECTIVE;
    float yaw=0.0f;
    float pitch=0.28f;
    float distance=7.5f;
    float verticalVelocity=0.0f;
    float walkClock=0.0f;
    bool grounded=true;
    bool paused=false;
    bool moving=false;

    while (!WindowShouldClose()) {
        const float dt=std::min(GetFrameTime(),1.0f/20.0f);
        if (IsKeyPressed(KEY_F11)) ToggleFullscreen();
        if (IsKeyPressed(KEY_ESCAPE)) break;
        if (IsKeyPressed(KEY_P)) paused=!paused;
        if (IsMouseButtonDown(MOUSE_BUTTON_RIGHT)) {
            const Vector2 delta=GetMouseDelta();
            yaw-=delta.x*0.0045f;
            pitch=std::clamp(pitch+delta.y*0.0035f,-0.05f,0.95f);
            HideCursor();
        } else ShowCursor();
        distance=std::clamp(distance-GetMouseWheelMove()*0.8f,3.0f,18.0f);

        Vector3 movement{0,0,0};
        if (!paused) {
            if (IsKeyDown(KEY_W)||IsKeyDown(KEY_UP)) movement.z-=1;
            if (IsKeyDown(KEY_S)||IsKeyDown(KEY_DOWN)) movement.z+=1;
            if (IsKeyDown(KEY_A)||IsKeyDown(KEY_LEFT)) movement.x-=1;
            if (IsKeyDown(KEY_D)||IsKeyDown(KEY_RIGHT)) movement.x+=1;
            const float length=std::sqrt(movement.x*movement.x+movement.z*movement.z);
            moving=length>0.01f;
            if (moving) {
                movement.x/=length;
                movement.z/=length;
                const float speed=4.8f*dt;
                player.x+=(movement.x*std::cos(yaw)-movement.z*std::sin(yaw))*speed;
                player.z+=(movement.x*std::sin(yaw)+movement.z*std::cos(yaw))*speed;
                walkClock+=dt*9.0f;
            }
            if (IsKeyPressed(KEY_SPACE)&&grounded) { verticalVelocity=5.4f; grounded=false; }
            verticalVelocity-=12.5f*dt;
            player.y+=verticalVelocity*dt;
            if (player.y<0.9f) { player.y=0.9f; verticalVelocity=0; grounded=true; }
        }

        camera.target={player.x,player.y+0.9f,player.z};
        camera.position={player.x+std::sin(yaw)*std::cos(pitch)*distance,
                         player.y+2.0f+std::sin(pitch)*distance,
                         player.z+std::cos(yaw)*std::cos(pitch)*distance};

        BeginDrawing();
        ClearBackground({15,22,34,255});
        BeginMode3D(camera);
        DrawPlane({0,-0.08f,0},{200,200},{42,70,53,255});
        DrawGrid(60,1.0f);
        for (const auto& object : objects) drawObject(object,player,walkClock,moving);
        DrawSphere({player.x,0.015f,player.z},0.20f,{10,15,20,100});
        EndMode3D();

        const int width=GetScreenWidth();
        DrawRectangleGradientV(0,0,width,58,{18,27,42,245},{18,27,42,210});
        DrawText("LINO",20,13,22,{105,204,255,255});
        DrawText(projectName.c_str(),91,18,14,RAYWHITE);
        DrawText("GAME",width/2-24,20,12,{155,174,197,255});
        const char* state=paused?"PAUSED":"PLAYING";
        const int stateWidth=MeasureText(state,12);
        DrawText(state,width-24-stateWidth,21,12,paused ? ORANGE : Color{110,220,155,255});
        DrawRectangle(14,GetScreenHeight()-42,420,28,{15,22,34,205});
        DrawText("WASD / ARROWS  MOVE     SPACE  JUMP     P  PAUSE     F11  FULLSCREEN",24,GetScreenHeight()-33,10,LIGHTGRAY);
        DrawFPS(width-78,GetScreenHeight()-28);
        if (paused) {
            const char* label="PAUSED";
            DrawRectangle(width/2-100,GetScreenHeight()/2-35,200,70,{10,15,25,220});
            DrawText(label,width/2-MeasureText(label,26)/2,GetScreenHeight()/2-13,26,RAYWHITE);
        }
        EndDrawing();
    }

    for (auto& object : objects) if (object.hasModel) UnloadModel(object.model);
    CloseWindow();
    return 0;
}
