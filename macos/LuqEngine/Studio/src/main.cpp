#include "raylib.h"
#include "raymath.h"
#include <algorithm>
#include <cmath>
#include <cctype>
#include <filesystem>
#include <fstream>
#include <iomanip>
#include <sstream>
#include <string>
#include <vector>

struct SceneObject {
    std::string name;
    std::string type;
    std::string assetPath;
    Model model{};
    Vector3 position{0,0,0};
    Vector3 rotation{0,0,0};
    Vector3 scale{1,1,1};
    Color color{116,164,224,255};
    float metallic{0.15f};
    float roughness{0.55f};
};

static Model MakeModel(const std::string& type) {
    Mesh mesh{};
    if (type=="Sphere") mesh=GenMeshSphere(0.5f,32,24);
    else if (type=="Cylinder") mesh=GenMeshCylinder(0.5f,1.0f,32);
    else if (type=="Cone") mesh=GenMeshCone(0.55f,1.0f,32);
    else if (type=="Torus") mesh=GenMeshTorus(0.5f,0.16f,32,16);
    else if (type=="Plane") mesh=GenMeshPlane(2.0f,2.0f,16,16);
    else if (type=="Capsule") mesh=GenMeshHemiSphere(0.5f,16,16);
    else mesh=GenMeshCube(1.0f,1.0f,1.0f);
    Model model=LoadModelFromMesh(mesh);
    if (model.materialCount>0) {
        model.materials[0].maps[MATERIAL_MAP_DIFFUSE].color=WHITE;
        model.materials[0].maps[MATERIAL_MAP_SPECULAR].color=WHITE;
    }
    return model;
}

static void SaveScene(const std::filesystem::path& folder,const std::vector<SceneObject>& objects) {
    std::filesystem::create_directories(folder/"Scenes");
    std::ofstream out(folder/"Scenes"/"Main.linoscene");
    out<<std::setprecision(7);
    for (const auto& o:objects) {
        out<<o.type<<'|'<<o.name<<'|'<<o.assetPath<<'|'<<o.position.x<<'|'<<o.position.y<<'|'<<o.position.z<<'|'<<o.rotation.x<<'|'<<o.rotation.y<<'|'<<o.rotation.z<<'|'<<o.scale.x<<'|'<<o.scale.y<<'|'<<o.scale.z<<'|'<<static_cast<int>(o.color.r)<<'|'<<static_cast<int>(o.color.g)<<'|'<<static_cast<int>(o.color.b)<<'\n';
    }
}

static void LoadScene(const std::filesystem::path& folder,std::vector<SceneObject>& objects) {
    std::ifstream in(folder/"Scenes"/"Main.linoscene");
    if (!in) return;
    for (auto& o:objects) UnloadModel(o.model);
    objects.clear();
    std::string line;
    while (std::getline(in,line)) {
        std::stringstream s(line);
        SceneObject o;
        int r=116,g=164,b=224;
        char sep;
        if (!std::getline(s,o.type,'|') || !std::getline(s,o.name,'|') || !std::getline(s,o.assetPath,'|')) continue;
        s>>o.position.x>>sep>>o.position.y>>sep>>o.position.z>>sep>>o.rotation.x>>sep>>o.rotation.y>>sep>>o.rotation.z>>sep>>o.scale.x>>sep>>o.scale.y>>sep>>o.scale.z>>sep>>r>>sep>>g>>sep>>b;
        o.color={(unsigned char)r,(unsigned char)g,(unsigned char)b,255};
        if (o.type=="Imported" && !o.assetPath.empty()) o.model=LoadModel((folder/o.assetPath).string().c_str());
        else o.model=MakeModel(o.type);
        objects.push_back(o);
    }
}

static void AddObject(std::vector<SceneObject>& objects,const std::string& type) {
    SceneObject o;
    o.type=type;
    int count=1;
    for (const auto& item:objects) if (item.type==type) count++;
    o.name=type+" "+std::to_string(count);
    o.position={(float)((objects.size()%5)-2)*1.25f,0.5f,(float)((objects.size()/5)%5)*1.25f};
    o.model=MakeModel(type);
    objects.push_back(o);
}

static bool Hit(Rectangle r,Vector2 p) { return CheckCollisionPointRec(p,r); }

int main(int argc,char** argv) {
    SetConfigFlags(FLAG_WINDOW_RESIZABLE|FLAG_MSAA_4X_HINT);
    InitWindow(1440,900,"Lino Studio");
    SetTargetFPS(120);
    SetExitKey(KEY_NULL);
    Camera3D camera{};
    camera.position={7.5f,6.0f,9.0f};
    camera.target={0,0.5f,0};
    camera.up={0,1,0};
    camera.fovy=45;
    camera.projection=CAMERA_PERSPECTIVE;
    std::vector<SceneObject> objects;
    std::filesystem::path project=std::filesystem::current_path()/"LinoProject";
    if (argc>1) project=std::filesystem::absolute(argv[1]);
    std::filesystem::create_directories(project);
    if (!std::filesystem::exists(project/"project.lino")) { std::ofstream manifest(project/"project.lino"); manifest<<"{\n  \"format\": \"lino-project\",\n  \"version\": 1,\n  \"name\": \"Lino Project\",\n  \"engine\": \"Lino\",\n  \"packageIdentifier\": \"com.lino.game\",\n  \"packageVersion\": \"1.0.0\",\n  \"entryScene\": \"Scenes/Main.linoscene\"\n}\n"; }
    AddObject(objects,"Cube");
    AddObject(objects,"Plane");
    LoadScene(project,objects);
    int selected=0;
    int mode=0;
    int axis=0;
    bool showGrid=true;
    bool showHelp=false;
    std::string status="Ready";
    std::string projectText=project.string();
    while (!WindowShouldClose()) {
        Vector2 mouse=GetMousePosition();
        int w=GetScreenWidth(),h=GetScreenHeight();
        Rectangle left{0,48,236,(float)h-76};
        Rectangle right{(float)w-270,48,270,(float)h-76};
        if (IsMouseButtonDown(MOUSE_BUTTON_RIGHT) && !Hit(left,mouse) && !Hit(right,mouse)) UpdateCamera(&camera,CAMERA_ORBITAL);
        if (IsKeyPressed(KEY_ONE)) { AddObject(objects,"Cube"); selected=(int)objects.size()-1; }
        if (IsKeyPressed(KEY_TWO)) { AddObject(objects,"Sphere"); selected=(int)objects.size()-1; }
        if (IsKeyPressed(KEY_THREE)) { AddObject(objects,"Cylinder"); selected=(int)objects.size()-1; }
        if (IsKeyPressed(KEY_FOUR)) { AddObject(objects,"Cone"); selected=(int)objects.size()-1; }
        if (IsKeyPressed(KEY_FIVE)) { AddObject(objects,"Torus"); selected=(int)objects.size()-1; }
        if (IsKeyPressed(KEY_SIX)) { AddObject(objects,"Plane"); selected=(int)objects.size()-1; }
        if (IsKeyPressed(KEY_G)) mode=0;
        if (IsKeyPressed(KEY_R)) mode=1;
        if (IsKeyPressed(KEY_S)) mode=2;
        if (IsKeyPressed(KEY_X)) axis=0;
        if (IsKeyPressed(KEY_Y)) axis=1;
        if (IsKeyPressed(KEY_Z)) axis=2;
        if (IsKeyPressed(KEY_DELETE) && selected>=0 && selected<(int)objects.size()) {
            UnloadModel(objects[selected].model);
            objects.erase(objects.begin()+selected);
            selected=objects.empty()?-1:std::clamp(selected,0,(int)objects.size()-1);
        }
        if (IsKeyPressed(KEY_D) && selected>=0 && selected<(int)objects.size()) {
            SceneObject copy=objects[selected];
            copy.name+=" Copy";
            copy.position.x+=0.7f;
            copy.model=MakeModel(copy.type);
            objects.push_back(copy);
            selected=(int)objects.size()-1;
        }
        if (selected>=0 && selected<(int)objects.size()) {
            auto& o=objects[selected];
            float step=IsKeyDown(KEY_LEFT_SHIFT)?0.1f:0.025f;
            if (mode==0) {
                float v=(IsKeyDown(KEY_UP)||IsKeyDown(KEY_RIGHT)?step:0)-(IsKeyDown(KEY_DOWN)||IsKeyDown(KEY_LEFT)?step:0);
                if (axis==0) o.position.x+=v;
                if (axis==1) o.position.y+=v;
                if (axis==2) o.position.z+=v;
            } else if (mode==1) {
                if (IsKeyDown(KEY_LEFT)) o.rotation.y-=step*2;
                if (IsKeyDown(KEY_RIGHT)) o.rotation.y+=step*2;
                if (IsKeyDown(KEY_UP)) o.rotation.x-=step*2;
                if (IsKeyDown(KEY_DOWN)) o.rotation.x+=step*2;
            } else {
                float v=(IsKeyDown(KEY_UP)||IsKeyDown(KEY_RIGHT)?step:0)-(IsKeyDown(KEY_DOWN)||IsKeyDown(KEY_LEFT)?step:0);
                if (axis==0) o.scale.x=std::max(0.02f,o.scale.x+v);
                if (axis==1) o.scale.y=std::max(0.02f,o.scale.y+v);
                if (axis==2) o.scale.z=std::max(0.02f,o.scale.z+v);
            }
            if (IsKeyPressed(KEY_KP_ADD)||IsKeyPressed(KEY_EQUAL)) o.scale=Vector3Add(o.scale,{0.1f,0.1f,0.1f});
            if (IsKeyPressed(KEY_KP_SUBTRACT)||IsKeyPressed(KEY_MINUS)) o.scale=Vector3Scale(o.scale,0.9f);
            if (IsKeyPressed(KEY_C)) { o.color=ColorFromHSV((float)GetRandomValue(0,359),0.58f,0.92f); }
        }
        if (IsKeyPressed(KEY_F5)) { SaveScene(project,objects); status="Scene saved"; }
        if (IsKeyPressed(KEY_F1)) showHelp=!showHelp;
        if (IsFileDropped()) {
            FilePathList dropped=LoadDroppedFiles();
            for (unsigned int i=0;i<dropped.count;i++) {
                std::filesystem::path asset=dropped.paths[i];
                std::string ext=asset.extension().string();
                std::transform(ext.begin(),ext.end(),ext.begin(),[](unsigned char c){ return (char)std::tolower(c); });
                if (ext==".obj"||ext==".gltf"||ext==".glb"||ext==".iqm") {
                    std::filesystem::create_directories(project/"Assets"/"Models");
                    std::filesystem::path destination=project/"Assets"/"Models"/asset.filename();
                    std::error_code ec;
                    std::filesystem::copy_file(asset,destination,std::filesystem::copy_options::overwrite_existing,ec);
                    if (!ec) {
                        SceneObject imported;
                        imported.name=asset.stem().string();
                        imported.type="Imported";
                        imported.assetPath=std::filesystem::relative(destination,project).generic_string();
                        imported.model=LoadModel(destination.string().c_str());
                        if (imported.model.meshCount>0) {
                            imported.position={0,0.5f,0};
                            objects.push_back(imported);
                            selected=(int)objects.size()-1;
                            status="Imported "+asset.filename().string();
                        } else {
                            UnloadModel(imported.model);
                            status="Model import failed";
                        }
                    } else status="Could not copy imported asset";
                }
            }
            UnloadDroppedFiles(dropped);
        }
        if (IsKeyPressed(KEY_F6) && selected>=0 && selected<(int)objects.size()) {
            std::filesystem::create_directories(project/"Assets"/"Models");
            std::string file=(project/"Assets"/"Models"/(objects[selected].name+".obj")).string();
            ExportMesh(objects[selected].model.meshes[0],file.c_str());
            status="Exported "+file;
        }
        BeginDrawing();
        ClearBackground({18,22,31,255});
        DrawRectangle(0,0,w,48,{25,31,43,255});
        DrawText("LINO",16,13,22,{110,205,255,255});
        DrawText("STUDIO",77,17,14,LIGHTGRAY);
        DrawText(projectText.c_str(),180,18,12,GRAY);
        DrawText("FILE   EDIT   OBJECT   MESH   VIEW   BUILD",w-510,17,12,LIGHTGRAY);
        DrawRectangle(0,48,236,h-76,{27,33,45,255});
        DrawText("SCENE HIERARCHY",14,64,13,SKYBLUE);
        DrawLine(12,86,224,86,{63,75,94,255});
        for (int i=0;i<(int)objects.size();i++) {
            Rectangle row{8,96+i*29.0f,218,26};
            if (Hit(row,mouse) && IsMouseButtonPressed(MOUSE_BUTTON_LEFT)) selected=i;
            DrawRectangleRec(row,i==selected?Color{48,91,129,255}:Color{32,40,54,255});
            DrawText(objects[i].name.c_str(),18,(int)row.y+6,12,i==selected?RAYWHITE:LIGHTGRAY);
        }
        DrawText("CREATE",14,h-164,12,SKYBLUE);
        const char* names[]={"Cube","Sphere","Cylinder","Cone","Torus","Plane"};
        for (int i=0;i<6;i++) {
            Rectangle b{10+(i%2)*108.0f,h-142+(i/2)*31.0f,102,26};
            DrawRectangleRec(b,Hit(b,mouse)?Color{57,100,139,255}:Color{43,54,71,255});
            DrawText(names[i],(int)b.x+8,(int)b.y+7,11,RAYWHITE);
            if (Hit(b,mouse)&&IsMouseButtonPressed(MOUSE_BUTTON_LEFT)) { AddObject(objects,names[i]); selected=(int)objects.size()-1; }
        }
        DrawRectangle(w-270,48,270,h-76,{27,33,45,255});
        DrawText("INSPECTOR",w-252,64,13,SKYBLUE);
        DrawLine(w-256,86,w-14,86,{63,75,94,255});
        if (selected>=0 && selected<(int)objects.size()) {
            auto& o=objects[selected];
            DrawText(o.name.c_str(),w-252,102,16,RAYWHITE);
            DrawText("TRANSFORM",w-252,137,11,SKYBLUE);
            DrawText(TextFormat("Position  %.2f  %.2f  %.2f",o.position.x,o.position.y,o.position.z),w-252,158,11,LIGHTGRAY);
            DrawText(TextFormat("Rotation  %.2f  %.2f  %.2f",o.rotation.x,o.rotation.y,o.rotation.z),w-252,180,11,LIGHTGRAY);
            DrawText(TextFormat("Scale     %.2f  %.2f  %.2f",o.scale.x,o.scale.y,o.scale.z),w-252,202,11,LIGHTGRAY);
            DrawText("MATERIAL",w-252,242,11,SKYBLUE);
            DrawText(TextFormat("Metallic %.2f",o.metallic),w-252,263,11,LIGHTGRAY);
            DrawText(TextFormat("Roughness %.2f",o.roughness),w-252,284,11,LIGHTGRAY);
            DrawRectangle(w-252,315,226,28,o.color);
            DrawText("C: random material color",w-252,353,10,GRAY);
            DrawText("D: duplicate   DEL: delete",w-252,382,10,GRAY);
            DrawText("F6: export selected OBJ",w-252,401,10,GRAY);
            DrawText("Drop OBJ / GLTF / GLB / IQM",w-252,420,10,GRAY);
        }
        int viewportX=236,viewportW=w-506;
        BeginMode3D(camera);
        if (showGrid) DrawGrid(40,1.0f);
        for (int i=0;i<(int)objects.size();i++) {
            auto& o=objects[i];
            DrawModelEx(o.model,o.position,{0,1,0},o.rotation.y*RAD2DEG,o.scale,o.color);
            if (i==selected) {
                Vector3 p=o.position;
                BoundingBox bounds=GetModelBoundingBox(o.model); bounds.min=Vector3Add(bounds.min,p); bounds.max=Vector3Add(bounds.max,p); DrawBoundingBox(bounds,YELLOW);
                DrawLine3D(p,Vector3Add(p,{1.0f,0,0}),RED);
                DrawLine3D(p,Vector3Add(p,{0,1.0f,0}),GREEN);
                DrawLine3D(p,Vector3Add(p,{0,0,1.0f}),BLUE);
            }
        }
        EndMode3D();
        DrawRectangle(viewportX,48,viewportW,32,{32,40,54,220});
        DrawText("VIEWPORT   |   RIGHT MOUSE: ORBIT   |   WHEEL: ZOOM",viewportX+12,58,10,LIGHTGRAY);
        DrawRectangle(236,h-28,w-506,28,{25,31,43,255});
        DrawText(status.c_str(),250,h-20,10,GREEN);
        DrawText(mode==0?"MOVE  (G)":mode==1?"ROTATE  (R)":"SCALE  (S)",w-390,h-20,10,SKYBLUE);
        if (showHelp) {
            DrawRectangle(w/2-270,h/2-170,540,340,{16,20,29,245});
            DrawText("LINO STUDIO SHORTCUTS",w/2-240,h/2-140,20,RAYWHITE);
            DrawText("1-6 Create primitives     G/R/S Move Rotate Scale",w/2-240,h/2-94,13,LIGHTGRAY);
            DrawText("X/Y/Z Select axis         Arrows transform selected object",w/2-240,h/2-64,13,LIGHTGRAY);
            DrawText("Shift: fine movement      D duplicate      Delete remove",w/2-240,h/2-34,13,LIGHTGRAY);
            DrawText("C material color          F5 save scene    F6 export OBJ",w/2-240,h/2-4,13,LIGHTGRAY);
            DrawText("Right mouse orbit          F1 close help",w/2-240,h/2+26,13,LIGHTGRAY);
            DrawText("Drop OBJ, glTF, GLB or IQM files into the viewport to import.",w/2-240,h/2+56,12,LIGHTGRAY);
            DrawText("Save creates Scenes/Main.linoscene in the project folder.",w/2-240,h/2+76,12,SKYBLUE);
        }
        EndDrawing();
    }
    SaveScene(project,objects);
    for (auto& o:objects) UnloadModel(o.model);
    CloseWindow();
    return 0;
}
