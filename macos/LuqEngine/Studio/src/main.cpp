#include "raylib.h"
#include "raymath.h"
#include <nlohmann/json.hpp>
#include "ProjectFormat.hpp"
#include <algorithm>
#include <cmath>
#include <cfloat>
#include <cctype>
#include <filesystem>
#include <fstream>
#include <iomanip>
#include <sstream>
#include <stdexcept>
#include <ctime>
#include <string>
#include <utility>
#include <vector>

struct TransformKey { float time{}; Vector3 position{}; Vector3 rotation{}; Vector3 scale{1,1,1}; };
struct BoneKey { float time{}; Vector3 rotation{}; };
struct RigBone { std::string name; int parent{-1}; Vector3 head{}; Vector3 tail{}; Vector3 rotation{}; std::vector<BoneKey> keys; };

struct SceneObject {
    nlohmann::json metadata=nlohmann::json::object();
    std::string id;
    bool visible{true};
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
    bool meshDirty{false};
    std::vector<TransformKey> animationKeys;
    std::vector<RigBone> rig;
    std::vector<std::pair<std::string,std::string>> retargetMap;
};

static Model MakeModel(const std::string& type) {
    Mesh mesh{};
    if (type=="Sphere") mesh=GenMeshSphere(0.5f,32,24);
    else if (type=="Cylinder") mesh=GenMeshCylinder(0.5f,1.0f,32);
    else if (type=="Cone") mesh=GenMeshCone(0.55f,1.0f,32);
    else if (type=="Torus") mesh=GenMeshTorus(0.5f,0.16f,32,16);
    else if (type=="Plane") mesh=GenMeshPlane(2.0f,2.0f,16,16);
    else if (type=="Capsule") {
        mesh=GenMeshSphere(0.5f,32,24);
        for (int i=0;i<mesh.vertexCount;i++) mesh.vertices[i*3+1]+=(mesh.vertices[i*3+1]>=0?0.5f:-0.5f);
    }
    else mesh=GenMeshCube(1.0f,1.0f,1.0f);
    Model model=LoadModelFromMesh(mesh);
    if (model.materialCount>0) {
        model.materials[0].maps[MATERIAL_MAP_DIFFUSE].color=WHITE;
        model.materials[0].maps[MATERIAL_MAP_SPECULAR].color=WHITE;
    }
    return model;
}

static void SaveScene(const std::filesystem::path& folder,std::vector<SceneObject>& objects) {
    std::filesystem::create_directories(folder/"Scenes");
    std::filesystem::create_directories(folder/"Assets"/"Models");
    nlohmann::json scene={{"format","luqscene"},{"version",1},{"name","Main"},{"objects",nlohmann::json::array()}};
    for (auto& object:objects) {
        if (object.meshDirty && object.model.meshCount>0) {
            std::filesystem::path asset=folder/"Assets"/"Models"/(object.name+".obj");
            if (ExportMesh(object.model.meshes[0],asset.string().c_str())) {
                object.type="mesh";
                object.assetPath=std::filesystem::relative(asset,folder).generic_string();
                object.meshDirty=false;
            }
        }
        nlohmann::json item=object.metadata.is_object()?object.metadata:nlohmann::json::object();
        if (object.id.empty()) object.id=object.name;
        item["id"]=object.id;
        item["name"]=object.name;
        std::string sceneType=object.type;
        std::string sceneMesh=object.assetPath;
        if (object.type=="Cube") { sceneType="mesh"; sceneMesh="builtin:cube"; }
        else if (object.type=="Sphere") { sceneType="mesh"; sceneMesh="builtin:sphere"; }
        else if (object.type=="Cylinder") { sceneType="mesh"; sceneMesh="builtin:cylinder"; }
        else if (object.type=="Cone") { sceneType="mesh"; sceneMesh="builtin:cone"; }
        else if (object.type=="Torus") { sceneType="mesh"; sceneMesh="builtin:torus"; }
        else if (object.type=="Plane") { sceneType="mesh"; sceneMesh="builtin:plane"; }
        else if (object.type=="Capsule") { sceneType="mesh"; sceneMesh="builtin:capsule"; }
        item["type"]=sceneType;
        item["position"]={object.position.x,object.position.y,object.position.z};
        item["rotation"]={object.rotation.x,object.rotation.y,object.rotation.z};
        item["scale"]={object.scale.x,object.scale.y,object.scale.z};
        item["color"]={object.color.r,object.color.g,object.color.b,object.color.a};
        if (!sceneMesh.empty()) item["mesh"]=sceneMesh;
        item["animation"]={{"framesPerSecond",30},{"keys",nlohmann::json::array()}};
        item["rig"]=nlohmann::json::array();
        for(const auto& bone:object.rig) {
            nlohmann::json b={{"name",bone.name},{"parent",bone.parent},{"head",{bone.head.x,bone.head.y,bone.head.z}},{"tail",{bone.tail.x,bone.tail.y,bone.tail.z}},{"rotation",{bone.rotation.x,bone.rotation.y,bone.rotation.z}},{"keys",nlohmann::json::array()}};
            for(const auto& key:bone.keys) b["keys"].push_back({{"time",key.time},{"rotation",{key.rotation.x,key.rotation.y,key.rotation.z}}});
            item["rig"].push_back(b);
        }
        item["retargetMap"]=nlohmann::json::array();
        for(const auto& mapping:object.retargetMap) item["retargetMap"].push_back({{"source",mapping.first},{"target",mapping.second}});
        for(const auto& key:object.animationKeys) item["animation"]["keys"].push_back({{"time",key.time},{"position",{key.position.x,key.position.y,key.position.z}},{"rotation",{key.rotation.x,key.rotation.y,key.rotation.z}},{"scale",{key.scale.x,key.scale.y,key.scale.z}}});
        scene["objects"].push_back(item);
    }
    try { lino::project_format::writeJsonAtomically(folder/"Scenes"/"Main.luqscene",scene); }
    catch (const std::exception& error) { TraceLog(LOG_ERROR,"Scene save failed: %s",error.what()); }
}
static void LoadScene(const std::filesystem::path& folder,std::vector<SceneObject>& objects) {
    std::ifstream in(folder/"Scenes"/"Main.luqscene");
    if (!in) return;
    nlohmann::json scene;
    try { in>>scene; } catch (const std::exception& error) { TraceLog(LOG_ERROR,"Scene load failed: %s",error.what()); return; }
    if (!lino::project_format::validScene(scene)) { TraceLog(LOG_ERROR,"Scene rejected: unsupported format version or invalid object list."); return; }
    for (auto& object:objects) UnloadModel(object.model);
    objects.clear();
    for (const auto& item:scene["objects"]) {
        if (!item.is_object()) continue;
        SceneObject object;
        object.metadata=item;
        object.id=item.value("id",std::string{});
        object.name=item.value("name",std::string{"Object"});
        object.type=item.value("type",std::string{"mesh"});
        auto readVector=[&](const char* key,Vector3 fallback) {
            if (!item.contains(key)||!item[key].is_array()||item[key].size()<3) return fallback;
            return Vector3{item[key][0].get<float>(),item[key][1].get<float>(),item[key][2].get<float>()};
        };
        object.position=readVector("position",{0,0,0});
        object.rotation=readVector("rotation",{0,0,0});
        object.scale=readVector("scale",{1,1,1});
        if(item.contains("animation")&&item["animation"].is_object()&&item["animation"].contains("keys")&&item["animation"]["keys"].is_array()) {
            for(const auto& key:item["animation"]["keys"]) {
                if(!key.is_object()) continue;
                auto vectorFrom=[&](const char* name,Vector3 fallback) {
                    if(!key.contains(name)||!key[name].is_array()||key[name].size()<3) return fallback;
                    return Vector3{key[name][0].get<float>(),key[name][1].get<float>(),key[name][2].get<float>()};
                };
                object.animationKeys.push_back({key.value("time",0.0f),vectorFrom("position",object.position),vectorFrom("rotation",object.rotation),vectorFrom("scale",object.scale)});
            }
            std::sort(object.animationKeys.begin(),object.animationKeys.end(),[](const TransformKey& a,const TransformKey& b){return a.time<b.time;});
        }
        if (item.contains("color")&&item["color"].is_array()&&item["color"].size()>=3) {
            object.color={(unsigned char)item["color"][0].get<int>(),(unsigned char)item["color"][1].get<int>(),(unsigned char)item["color"][2].get<int>(),255};
        }
        if(item.contains("rig")&&item["rig"].is_array()) for(const auto& b:item["rig"]) {
            if(!b.is_object()) continue;
            auto boneVector=[&](const char* name,Vector3 fallback) { if(!b.contains(name)||!b[name].is_array()||b[name].size()<3) return fallback; return Vector3{b[name][0].get<float>(),b[name][1].get<float>(),b[name][2].get<float>()}; };
            RigBone bone; bone.name=b.value("name",std::string{"Bone"}); bone.parent=b.value("parent",-1); bone.head=boneVector("head",{0,0,0}); bone.tail=boneVector("tail",{0,0.5f,0}); bone.rotation=boneVector("rotation",{0,0,0});
            if(b.contains("keys")&&b["keys"].is_array()) for(const auto& k:b["keys"]) if(k.is_object()&&k.contains("rotation")&&k["rotation"].is_array()&&k["rotation"].size()>=3) bone.keys.push_back({k.value("time",0.0f),{k["rotation"][0].get<float>(),k["rotation"][1].get<float>(),k["rotation"][2].get<float>()}});
            std::sort(bone.keys.begin(),bone.keys.end(),[](const BoneKey& a,const BoneKey& c){return a.time<c.time;}); object.rig.push_back(std::move(bone));
        }
        if(item.contains("retargetMap")&&item["retargetMap"].is_array()) for(const auto& m:item["retargetMap"]) if(m.is_object()) object.retargetMap.emplace_back(m.value("source",std::string{}),m.value("target",std::string{}));
        std::string meshPath=item.value("mesh",std::string{});
        std::string primitive="Cube";
        if (meshPath=="builtin:plane") primitive="Plane";
        else if (meshPath=="builtin:sphere") primitive="Sphere";
        else if (meshPath=="builtin:cylinder") primitive="Cylinder";
        else if (meshPath=="builtin:cone") primitive="Cone";
        else if (meshPath=="builtin:torus") primitive="Torus";
        else if (meshPath=="builtin:capsule") primitive="Capsule";
        else if (object.type=="character") primitive="Capsule";
        else if (object.type=="trigger"||object.type=="point_light"||object.type=="directional_light") primitive="Sphere";
        else if (object.type=="camera") { primitive="Cube"; object.visible=false; }
        else if (!meshPath.empty()&&meshPath.rfind("builtin:",0)!=0) {
            object.assetPath=meshPath;
            object.model=LoadModel((folder/meshPath).string().c_str());
        }
        if (object.model.meshCount==0) object.model=MakeModel(primitive);
        objects.push_back(std::move(object));
    }
}
static void AddObject(std::vector<SceneObject>& objects,const std::string& type) {
    SceneObject o;
    o.type=type;
    o.id=type+"-"+std::to_string(objects.size()+1);
    int count=1;
    for (const auto& item:objects) if (item.type==type) count++;
    o.name=type+" "+std::to_string(count);
    o.position={(float)((objects.size()%5)-2)*1.25f,0.5f,(float)((objects.size()/5)%5)*1.25f};
    o.model=MakeModel(type);
    objects.push_back(o);
}

static bool Hit(Rectangle r,Vector2 p) { return CheckCollisionPointRec(p,r); }

static RayCollision IntersectHorizontalPlane(Ray ray,float y) {
    RayCollision collision{};
    if (std::fabs(ray.direction.y)<0.000001f) return collision;
    float distance=(y-ray.position.y)/ray.direction.y;
    if (distance<0.0f) return collision;
    collision.hit=true;
    collision.distance=distance;
    collision.point=Vector3Add(ray.position,Vector3Scale(ray.direction,distance));
    collision.normal={0,1,0};
    return collision;
}

static Vector3 LerpVector(Vector3 a,Vector3 b,float t) { return Vector3Add(a,Vector3Scale(Vector3Subtract(b,a),t)); }
static void AddTransformKey(SceneObject& object,float time) {
    auto it=std::lower_bound(object.animationKeys.begin(),object.animationKeys.end(),time,[](const TransformKey& key,float value){return key.time<value;});
    TransformKey key{time,object.position,object.rotation,object.scale};
    if(it!=object.animationKeys.end()&&std::fabs(it->time-time)<0.0001f) *it=key;
    else object.animationKeys.insert(it,key);
}
static void AddBoneKey(RigBone& bone,float time) {
    auto it=std::lower_bound(bone.keys.begin(),bone.keys.end(),time,[](const BoneKey& key,float value){return key.time<value;});
    BoneKey key{time,bone.rotation}; if(it!=bone.keys.end()&&std::fabs(it->time-time)<0.0001f) *it=key; else bone.keys.insert(it,key);
}
static void SampleBone(RigBone& bone,float time) {
    if(bone.keys.empty()) return;
    if(time<=bone.keys.front().time) { bone.rotation=bone.keys.front().rotation; return; }
    if(time>=bone.keys.back().time) { bone.rotation=bone.keys.back().rotation; return; }
    auto upper=std::upper_bound(bone.keys.begin(),bone.keys.end(),time,[](float value,const BoneKey& key){return value<key.time;});
    const auto& b=*upper; const auto& a=*(upper-1); bone.rotation=LerpVector(a.rotation,b.rotation,(time-a.time)/std::max(0.0001f,b.time-a.time));
}
static Vector3 RotateBonePoint(Vector3 p,Vector3 pivot,Vector3 rotation) { return Vector3Add(pivot,Vector3Transform(Vector3Subtract(p,pivot),MatrixRotateXYZ(rotation))); }
static void SampleRig(SceneObject& object,float time) { for(auto& bone:object.rig) SampleBone(bone,time); }
static void AddHumanoidRig(SceneObject& object) {
    object.rig.clear();
    object.rig.push_back({"Root",-1,{0,0,0},{0,0.12f,0},{},{}});
    object.rig.push_back({"Spine",0,{0,0.12f,0},{0,0.75f,0},{},{}});
    object.rig.push_back({"Head",1,{0,0.75f,0},{0,1.05f,0},{},{}});
    object.rig.push_back({"LeftArm",1,{-0.05f,0.68f,0},{-0.42f,0.35f,0},{},{}});
    object.rig.push_back({"RightArm",1,{0.05f,0.68f,0},{0.42f,0.35f,0},{},{}});
    object.rig.push_back({"LeftLeg",0,{-0.12f,0.12f,0},{-0.16f,-0.48f,0},{},{}});
    object.rig.push_back({"RightLeg",0,{0.12f,0.12f,0},{0.16f,-0.48f,0},{},{}});
}
static void RetargetRig(SceneObject& source,SceneObject& target) {
    for(const auto& mapping:source.retargetMap) {
        auto from=std::find_if(source.rig.begin(),source.rig.end(),[&](const RigBone& b){return b.name==mapping.first;});
        auto to=std::find_if(target.rig.begin(),target.rig.end(),[&](const RigBone& b){return b.name==mapping.second;});
        if(from!=source.rig.end()&&to!=target.rig.end()) to->rotation=from->rotation;
    }
}
static void SampleTransform(SceneObject& object,float time) {
    if(object.animationKeys.empty()) return;
    if(time<=object.animationKeys.front().time) { const auto& k=object.animationKeys.front(); object.position=k.position; object.rotation=k.rotation; object.scale=k.scale; return; }
    if(time>=object.animationKeys.back().time) { const auto& k=object.animationKeys.back(); object.position=k.position; object.rotation=k.rotation; object.scale=k.scale; return; }
    auto upper=std::upper_bound(object.animationKeys.begin(),object.animationKeys.end(),time,[](float value,const TransformKey& key){return value<key.time;});
    const auto& b=*upper; const auto& a=*(upper-1);
    float t=(time-a.time)/std::max(0.0001f,b.time-a.time);
    object.position=LerpVector(a.position,b.position,t);
    object.rotation=LerpVector(a.rotation,b.rotation,t);
    object.scale=LerpVector(a.scale,b.scale,t);
}


static Vector3 VertexWorld(const SceneObject& object,int index) {
    const Mesh& mesh=object.model.meshes[0];
    float x=mesh.vertices[index*3]*object.scale.x;
    float y=mesh.vertices[index*3+1]*object.scale.y;
    float z=mesh.vertices[index*3+2]*object.scale.z;
    Vector3 rotated=Vector3Transform({x,y,z},MatrixRotateXYZ(object.rotation));
    return Vector3Add(object.position,rotated);
}


static Vector3 MeshVertex(const Mesh& mesh,int index) { return {mesh.vertices[index*3],mesh.vertices[index*3+1],mesh.vertices[index*3+2]}; }
static void AppendTriangle(std::vector<Vector3>& vertices,Vector3 a,Vector3 b,Vector3 c) { vertices.push_back(a); vertices.push_back(b); vertices.push_back(c); }
static void ReplaceMesh(SceneObject& object,const std::vector<Vector3>& vertices) {
    if (vertices.empty()) return;
    Mesh mesh{};
    mesh.vertexCount=(int)vertices.size(); mesh.triangleCount=mesh.vertexCount/3;
    mesh.vertices=(float*)MemAlloc((unsigned int)(mesh.vertexCount*3*sizeof(float)));
    mesh.normals=(float*)MemAlloc((unsigned int)(mesh.vertexCount*3*sizeof(float)));
    mesh.texcoords=(float*)MemAlloc((unsigned int)(mesh.vertexCount*2*sizeof(float)));
    for (int i=0;i<mesh.vertexCount;i++) {
        mesh.vertices[i*3]=vertices[i].x; mesh.vertices[i*3+1]=vertices[i].y; mesh.vertices[i*3+2]=vertices[i].z;
        mesh.texcoords[i*2]=0; mesh.texcoords[i*2+1]=0;
    }
    for (int i=0;i<mesh.vertexCount;i+=3) {
        Vector3 n=Vector3Normalize(Vector3CrossProduct(Vector3Subtract(vertices[i+1],vertices[i]),Vector3Subtract(vertices[i+2],vertices[i])));
        for (int j=0;j<3;j++) { mesh.normals[(i+j)*3]=n.x; mesh.normals[(i+j)*3+1]=n.y; mesh.normals[(i+j)*3+2]=n.z; }
    }
    UploadMesh(&mesh,true);
    Model replacement=LoadModelFromMesh(mesh);
    if (replacement.materialCount>0) replacement.materials[0].maps[MATERIAL_MAP_DIFFUSE].color=WHITE;
    UnloadModel(object.model); object.model=replacement; object.meshDirty=true;
}
static int MeshTriangleIndex(const Mesh& mesh,int triangle,int corner) { int i=triangle*3+corner; return mesh.indices?(int)mesh.indices[i]:i; }
static bool ExtrudeFace(SceneObject& object,int face,float distance) {
    if (object.model.meshCount==0) return false;
    const Mesh& mesh=object.model.meshes[0];
    if (face<0||face>=mesh.triangleCount||!mesh.vertices) return false;
    std::vector<Vector3> out; out.reserve((mesh.triangleCount+7)*3);
    Vector3 a=MeshVertex(mesh,MeshTriangleIndex(mesh,face,0)),b=MeshVertex(mesh,MeshTriangleIndex(mesh,face,1)),c=MeshVertex(mesh,MeshTriangleIndex(mesh,face,2));
    Vector3 n=Vector3Normalize(Vector3CrossProduct(Vector3Subtract(b,a),Vector3Subtract(c,a))),offset=Vector3Scale(n,distance);
    for (int t=0;t<mesh.triangleCount;t++) if(t!=face) AppendTriangle(out,MeshVertex(mesh,MeshTriangleIndex(mesh,t,0)),MeshVertex(mesh,MeshTriangleIndex(mesh,t,1)),MeshVertex(mesh,MeshTriangleIndex(mesh,t,2)));
    Vector3 A=Vector3Add(a,offset),B=Vector3Add(b,offset),C=Vector3Add(c,offset);
    AppendTriangle(out,A,B,C);
    AppendTriangle(out,a,b,B); AppendTriangle(out,a,B,A);
    AppendTriangle(out,b,c,C); AppendTriangle(out,b,C,B);
    AppendTriangle(out,c,a,A); AppendTriangle(out,c,A,C);
    ReplaceMesh(object,out); return true;
}
static bool InsetFace(SceneObject& object,int face,float factor) {
    if (object.model.meshCount==0) return false;
    const Mesh& mesh=object.model.meshes[0];
    if (face<0||face>=mesh.triangleCount||!mesh.vertices) return false;
    std::vector<Vector3> out; out.reserve((mesh.triangleCount+6)*3);
    Vector3 a=MeshVertex(mesh,MeshTriangleIndex(mesh,face,0)),b=MeshVertex(mesh,MeshTriangleIndex(mesh,face,1)),c=MeshVertex(mesh,MeshTriangleIndex(mesh,face,2));
    Vector3 center=Vector3Scale(Vector3Add(Vector3Add(a,b),c),1.0f/3.0f);
    Vector3 A=Vector3Add(center,Vector3Scale(Vector3Subtract(a,center),factor));
    Vector3 B=Vector3Add(center,Vector3Scale(Vector3Subtract(b,center),factor));
    Vector3 C=Vector3Add(center,Vector3Scale(Vector3Subtract(c,center),factor));
    for (int t=0;t<mesh.triangleCount;t++) if(t!=face) AppendTriangle(out,MeshVertex(mesh,MeshTriangleIndex(mesh,t,0)),MeshVertex(mesh,MeshTriangleIndex(mesh,t,1)),MeshVertex(mesh,MeshTriangleIndex(mesh,t,2)));
    AppendTriangle(out,A,B,C);
    AppendTriangle(out,a,b,B); AppendTriangle(out,a,B,A);
    AppendTriangle(out,b,c,C); AppendTriangle(out,b,C,B);
    AppendTriangle(out,c,a,A); AppendTriangle(out,c,A,C);
    ReplaceMesh(object,out); return true;
}
static bool GeneratePlanarUV(SceneObject& object) {
    if(object.model.meshCount==0) return false;
    Mesh& mesh=object.model.meshes[0];
    if(!mesh.vertices||!mesh.texcoords) return false;
    Vector3 lo={FLT_MAX,FLT_MAX,FLT_MAX},hi={-FLT_MAX,-FLT_MAX,-FLT_MAX};
    for(int i=0;i<mesh.vertexCount;i++) {
        Vector3 p=MeshVertex(mesh,i);
        lo.x=std::min(lo.x,p.x); lo.y=std::min(lo.y,p.y); lo.z=std::min(lo.z,p.z);
        hi.x=std::max(hi.x,p.x); hi.y=std::max(hi.y,p.y); hi.z=std::max(hi.z,p.z);
    }
    float sx=std::max(hi.x-lo.x,0.0001f),sy=std::max(hi.y-lo.y,0.0001f),sz=std::max(hi.z-lo.z,0.0001f);
    for(int t=0;t<mesh.triangleCount;t++) {
        int ia=MeshTriangleIndex(mesh,t,0),ib=MeshTriangleIndex(mesh,t,1),ic=MeshTriangleIndex(mesh,t,2);
        Vector3 a=MeshVertex(mesh,ia),b=MeshVertex(mesh,ib),c=MeshVertex(mesh,ic);
        Vector3 n=Vector3CrossProduct(Vector3Subtract(b,a),Vector3Subtract(c,a));
        int axis=std::fabs(n.x)>std::fabs(n.y)?(std::fabs(n.x)>std::fabs(n.z)?0:2):(std::fabs(n.y)>std::fabs(n.z)?1:2);
        for(int k=0;k<3;k++) {
            int index=MeshTriangleIndex(mesh,t,k); Vector3 p=MeshVertex(mesh,index);
            if(axis==0) { mesh.texcoords[index*2]=(p.z-lo.z)/sz; mesh.texcoords[index*2+1]=(p.y-lo.y)/sy; }
            else if(axis==1) { mesh.texcoords[index*2]=(p.x-lo.x)/sx; mesh.texcoords[index*2+1]=(p.z-lo.z)/sz; }
            else { mesh.texcoords[index*2]=(p.x-lo.x)/sx; mesh.texcoords[index*2+1]=(p.y-lo.y)/sy; }
        }
    }
    UpdateMeshBuffer(mesh,1,mesh.texcoords,mesh.vertexCount*2*sizeof(float),0);
    object.meshDirty=true;
    return true;
}
static bool BevelFace(SceneObject& object,int face,float width,float depth) {
    if(object.model.meshCount==0) return false;
    const Mesh& mesh=object.model.meshes[0];
    if(face<0||face>=mesh.triangleCount||!mesh.vertices) return false;
    std::vector<Vector3> out; out.reserve((mesh.triangleCount+6)*3);
    Vector3 a=MeshVertex(mesh,MeshTriangleIndex(mesh,face,0)),b=MeshVertex(mesh,MeshTriangleIndex(mesh,face,1)),c=MeshVertex(mesh,MeshTriangleIndex(mesh,face,2));
    Vector3 normal=Vector3Normalize(Vector3CrossProduct(Vector3Subtract(b,a),Vector3Subtract(c,a)));
    Vector3 center=Vector3Scale(Vector3Add(Vector3Add(a,b),c),1.0f/3.0f),shift=Vector3Scale(normal,depth);
    Vector3 A=Vector3Add(Vector3Add(center,Vector3Scale(Vector3Subtract(a,center),1.0f-width)),shift);
    Vector3 B=Vector3Add(Vector3Add(center,Vector3Scale(Vector3Subtract(b,center),1.0f-width)),shift);
    Vector3 C=Vector3Add(Vector3Add(center,Vector3Scale(Vector3Subtract(c,center),1.0f-width)),shift);
    for(int t=0;t<mesh.triangleCount;t++) if(t!=face) AppendTriangle(out,MeshVertex(mesh,MeshTriangleIndex(mesh,t,0)),MeshVertex(mesh,MeshTriangleIndex(mesh,t,1)),MeshVertex(mesh,MeshTriangleIndex(mesh,t,2)));
    AppendTriangle(out,A,B,C);
    AppendTriangle(out,a,b,B); AppendTriangle(out,a,B,A);
    AppendTriangle(out,b,c,C); AppendTriangle(out,b,C,B);
    AppendTriangle(out,c,a,A); AppendTriangle(out,c,A,C);
    ReplaceMesh(object,out); return true;
}
static bool SubdivideMesh(SceneObject& object) {
    if (object.model.meshCount==0) return false;
    const Mesh& mesh=object.model.meshes[0];
    if (!mesh.vertices||mesh.triangleCount>200000) return false;
    std::vector<Vector3> out; out.reserve((std::size_t)mesh.triangleCount*12);
    for(int t=0;t<mesh.triangleCount;t++) {
        Vector3 a=MeshVertex(mesh,MeshTriangleIndex(mesh,t,0)),b=MeshVertex(mesh,MeshTriangleIndex(mesh,t,1)),c=MeshVertex(mesh,MeshTriangleIndex(mesh,t,2));
        Vector3 ab=Vector3Scale(Vector3Add(a,b),0.5f),bc=Vector3Scale(Vector3Add(b,c),0.5f),ca=Vector3Scale(Vector3Add(c,a),0.5f);
        AppendTriangle(out,a,ab,ca); AppendTriangle(out,ab,b,bc); AppendTriangle(out,ca,bc,c); AppendTriangle(out,ab,bc,ca);
    }
    ReplaceMesh(object,out); return true;
}

static void RefreshMesh(SceneObject& object) {
    if (object.model.meshCount==0) return;
    Mesh& mesh=object.model.meshes[0];
    if (!mesh.vertices) return;
    std::vector<Vector3> normals(mesh.vertexCount,{0,0,0});
    for (int i=0;i<mesh.triangleCount*3;i+=3) {
        unsigned int ia=mesh.indices?mesh.indices[i]:i;
        unsigned int ib=mesh.indices?mesh.indices[i+1]:i+1;
        unsigned int ic=mesh.indices?mesh.indices[i+2]:i+2;
        Vector3 a={mesh.vertices[ia*3],mesh.vertices[ia*3+1],mesh.vertices[ia*3+2]};
        Vector3 b={mesh.vertices[ib*3],mesh.vertices[ib*3+1],mesh.vertices[ib*3+2]};
        Vector3 c={mesh.vertices[ic*3],mesh.vertices[ic*3+1],mesh.vertices[ic*3+2]};
        Vector3 n=Vector3CrossProduct(Vector3Subtract(b,a),Vector3Subtract(c,a));
        normals[ia]=Vector3Add(normals[ia],n);
        normals[ib]=Vector3Add(normals[ib],n);
        normals[ic]=Vector3Add(normals[ic],n);
    }
    if (mesh.normals) {
        for (int i=0;i<mesh.vertexCount;i++) {
            Vector3 n=Vector3Normalize(normals[i]);
            mesh.normals[i*3]=n.x;
            mesh.normals[i*3+1]=n.y;
            mesh.normals[i*3+2]=n.z;
        }
        UpdateMeshBuffer(mesh,2,mesh.normals,mesh.vertexCount*3*sizeof(float),0);
    }
    UpdateMeshBuffer(mesh,0,mesh.vertices,mesh.vertexCount*3*sizeof(float),0);
    object.meshDirty=true;
}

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
    if (!std::filesystem::exists(project/"project.lino")) {
        nlohmann::json manifest={{"format","lino-project"},{"version",1},{"name","Lino Project"},{"engine","Lino"},{"packageIdentifier","com.lino.game"},{"packageVersion","1.0.0"},{"entryScene","Scenes/Main.luqscene"}};
        try { lino::project_format::writeJsonAtomically(project/"project.lino",manifest); }
        catch (const std::exception& error) { TraceLog(LOG_ERROR,"Project manifest creation failed: %s",error.what()); CloseWindow(); return 2; }
    }
    try {
        std::ifstream manifestInput(project/"project.lino");
        nlohmann::json manifest;
        manifestInput >> manifest;
        if (!manifestInput || !lino::project_format::validProjectManifest(manifest)) throw std::runtime_error("project.lino is invalid or uses an unsupported version");
    } catch (const std::exception& error) {
        TraceLog(LOG_ERROR,"Project cannot be opened: %s",error.what());
        CloseWindow();
        return 2;
    }
    AddObject(objects,"Cube");
    AddObject(objects,"Plane");
    LoadScene(project,objects);
    const std::filesystem::path activeSceneFile=project/"Scenes"/"Main.luqscene";
    std::error_code sceneTimeError;
    auto observedSceneWrite=std::filesystem::last_write_time(activeSceneFile,sceneTimeError);
    int selected=0;
    int mode=0;
    int axis=0;
    bool meshEdit=false;
    int selectedVertex=-1;
    int selectedFace=-1;
    int currentFrame=0;
    int selectedBone=0;
    bool rigMode=false;
    bool animationPlaying=false;
    float animationClock=0.0f;
    bool showGrid=true;
    bool draggingObject=false;
    Vector3 dragOffset{};
    bool showHelp=false;
    std::string status="Ready";
    std::string projectText=project.string();
    auto importAsset=[&](const std::filesystem::path& source) {
        if (!std::filesystem::is_regular_file(source)) { status="Import failed: not a regular file"; return; }
        std::filesystem::path folder=project/"Assets"/"Imported";
        std::error_code ec;
        std::filesystem::create_directories(folder,ec);
        if (ec) { status="Import failed: cannot create asset folder"; return; }
        std::filesystem::path destination=folder/source.filename();
        for (int suffix=1;std::filesystem::exists(destination);suffix++) destination=folder/(source.stem().string()+"_"+std::to_string(suffix)+source.extension().string());
        std::filesystem::copy_file(source,destination,std::filesystem::copy_options::none,ec);
        if (ec) { status="Import failed: "+source.filename().string(); return; }
        std::string ext=destination.extension().string();
        std::transform(ext.begin(),ext.end(),ext.begin(),[](unsigned char c){ return (char)std::tolower(c); });
        std::string category="file";
        if (ext==".png"||ext==".jpg"||ext==".jpeg"||ext==".bmp"||ext==".tga"||ext==".gif"||ext==".webp"||ext==".tif"||ext==".tiff"||ext==".hdr") category="image";
        else if (ext==".obj"||ext==".gltf"||ext==".glb"||ext==".iqm"||ext==".m3d"||ext==".vox") category="3d-model";
        else if (ext==".wav"||ext==".mp3"||ext==".ogg"||ext==".flac"||ext==".xm"||ext==".mod") category="audio";
        else if (ext==".mp4"||ext==".mov"||ext==".avi"||ext==".mkv"||ext==".webm") category="video";
        else if (ext==".c"||ext==".h"||ext==".cc"||ext==".cpp"||ext==".hpp"||ext==".cxx"||ext==".cs"||ext==".java"||ext==".kt"||ext==".swift"||ext==".rs"||ext==".go"||ext==".py"||ext==".lua"||ext==".js"||ext==".ts"||ext==".html"||ext==".css"||ext==".json"||ext==".xml"||ext==".yaml"||ext==".yml"||ext==".sh"||ext==".md") category="source-code";
        nlohmann::json manifest=nlohmann::json::array();
        std::filesystem::path manifestPath=project/"Assets"/"ImportedAssets.json";
        if (std::filesystem::exists(manifestPath)) {
            std::ifstream input(manifestPath);
            if (!input) { status="Import failed: cannot read asset manifest"; return; }
            try { input>>manifest; }
            catch (const std::exception& error) { status="Import failed: asset manifest is invalid: "+std::string(error.what()); return; }
            if (!manifest.is_array()) { status="Import failed: asset manifest must contain an array"; return; }
        }
        manifest.push_back({{"name",source.filename().string()},{"path",std::filesystem::relative(destination,project).generic_string()},{"extension",ext},{"category",category}});
        try { lino::project_format::writeJsonAtomically(manifestPath,manifest); }
        catch (const std::exception& error) { TraceLog(LOG_ERROR,"Asset manifest save failed: %s",error.what()); }
        if (category=="3d-model") {
            Model model=LoadModel(destination.string().c_str());
            if (model.meshCount>0) {
                SceneObject imported;
                imported.name=source.stem().string();
                imported.type="Imported";
                imported.assetPath=std::filesystem::relative(destination,project).generic_string();
                imported.model=model;
                imported.position={0,0.5f,0};
                objects.push_back(std::move(imported));
                selected=(int)objects.size()-1;
                status="Imported model "+source.filename().string();
                return;
            }
            UnloadModel(model);
        }
        status="Imported "+source.filename().string()+" to Assets/Imported";
    };
    const auto liveStatusPath=project/".lino-studio.json";
    const auto liveRequestPath=project/".lino-mcp-request.json";
    const auto liveResponsePath=project/".lino-mcp-response.json";
    {
        nlohmann::json live={{"protocol","lino-live-editor"},{"version",1},{"startedAt",std::time(nullptr)}};
        std::ofstream out(liveStatusPath); out<<live.dump(2);
    }
    auto processLiveRequest=[&]() {
        if(!std::filesystem::exists(liveRequestPath)) return;
        nlohmann::json request;
        try { std::ifstream in(liveRequestPath); in>>request; } catch(...) { std::error_code ec; std::filesystem::remove(liveRequestPath,ec); return; }
        std::error_code removeError; std::filesystem::remove(liveRequestPath,removeError);
        nlohmann::json response={{"ok",false},{"error","Unsupported live editor command"}};
        try {
            const std::string action=request.value("action",std::string{});
            auto vectorFrom=[&](const char* key,Vector3 fallback) {
                if(!request.contains(key)||!request[key].is_array()||request[key].size()!=3) return fallback;
                return Vector3{request[key][0].get<float>(),request[key][1].get<float>(),request[key][2].get<float>()};
            };
            auto findObject=[&]() -> int {
                if(request.contains("object_id")) { auto id=request["object_id"].get<std::string>(); for(int i=0;i<(int)objects.size();i++) if(objects[i].id==id) return i; return -1; }
                if(request.contains("name")) { auto name=request["name"].get<std::string>(); for(int i=0;i<(int)objects.size();i++) if(objects[i].name==name) return i; return -1; }
                return selected>=0&&selected<(int)objects.size()?selected:-1;
            };
            if(action=="inspect") {
                nlohmann::json list=nlohmann::json::array();
                for(int i=0;i<(int)objects.size();i++) { const auto& o=objects[i]; list.push_back({{"id",o.id},{"name",o.name},{"type",o.type},{"selected",i==selected},{"position",{o.position.x,o.position.y,o.position.z}},{"rotation",{o.rotation.x,o.rotation.y,o.rotation.z}},{"scale",{o.scale.x,o.scale.y,o.scale.z}},{"meshCount",o.model.meshCount},{"vertexCount",o.model.meshCount?o.model.meshes[0].vertexCount:0},{"triangleCount",o.model.meshCount?o.model.meshes[0].triangleCount:0},{"animationKeys",o.animationKeys.size()},{"bones",o.rig.size()}}); }
                response={{"ok",true},{"active",true},{"selected",selected},{"objects",list},{"camera",{{"position",{camera.position.x,camera.position.y,camera.position.z}},{"target",{camera.target.x,camera.target.y,camera.target.z}}}},{"animationPlaying",animationPlaying},{"currentFrame",currentFrame},{"meshEdit",meshEdit},{"rigMode",rigMode}};
            } else if(action=="select") {
                int index=findObject(); if(index<0) throw std::runtime_error("Scene object not found"); selected=index; response={{"ok",true},{"selected",objects[selected].id}};
            } else if(action=="create") {
                std::string type=request.value("type",std::string("Cube")); static const std::vector<std::string> allowed={"Cube","Sphere","Cylinder","Cone","Torus","Plane","Capsule"};
                if(std::find(allowed.begin(),allowed.end(),type)==allowed.end()) throw std::runtime_error("Unsupported primitive type");
                AddObject(objects,type); selected=(int)objects.size()-1;
                if(request.contains("name")) objects[selected].name=request["name"].get<std::string>();
                if(request.contains("position")) objects[selected].position=vectorFrom("position",objects[selected].position);
                SaveScene(project,objects); response={{"ok",true},{"id",objects[selected].id},{"name",objects[selected].name}};
            } else if(action=="delete") {
                int index=findObject(); if(index<0) throw std::runtime_error("Scene object not found");
                std::string removed=objects[index].id; UnloadModel(objects[index].model); objects.erase(objects.begin()+index); selected=objects.empty()?-1:std::clamp(selected,0,(int)objects.size()-1); SaveScene(project,objects); response={{"ok",true},{"deleted",removed}};
            } else if(action=="transform") {
                int index=findObject(); if(index<0) throw std::runtime_error("Scene object not found"); auto& o=objects[index];
                if(request.contains("position")) o.position=vectorFrom("position",o.position);
                if(request.contains("rotation")) o.rotation=vectorFrom("rotation",o.rotation);
                if(request.contains("scale")) { auto v=vectorFrom("scale",o.scale); o.scale={std::max(.001f,v.x),std::max(.001f,v.y),std::max(.001f,v.z)}; }
                SaveScene(project,objects); response={{"ok",true},{"id",o.id},{"position",{o.position.x,o.position.y,o.position.z}},{"rotation",{o.rotation.x,o.rotation.y,o.rotation.z}},{"scale",{o.scale.x,o.scale.y,o.scale.z}}};
            } else if(action=="mesh_edit") {
                int index=findObject(); if(index<0) throw std::runtime_error("Scene object not found"); auto& o=objects[index];
                if(o.model.meshCount==0) throw std::runtime_error("Selected object has no editable mesh");
                int face=request.value("face",-1); float amount=request.value("amount",0.25f); bool changed=false;
                const std::string operation=request.value("operation",std::string{});
                if(operation=="subdivide") changed=SubdivideMesh(o);
                else if(operation=="extrude") changed=ExtrudeFace(o,face,amount);
                else if(operation=="inset") changed=InsetFace(o,face,std::clamp(amount,.05f,.95f));
                else if(operation=="bevel") changed=BevelFace(o,face,std::clamp(amount,.01f,.9f),request.value("depth",.035f));
                else if(operation=="planar_uv") changed=GeneratePlanarUV(o);
                else throw std::runtime_error("Mesh operation must be subdivide, extrude, inset, bevel or planar_uv");
                if(!changed) throw std::runtime_error("Mesh operation failed; check the selected face and mesh");
                SaveScene(project,objects); response={{"ok",true},{"operation",operation},{"vertices",o.model.meshes[0].vertexCount},{"triangles",o.model.meshes[0].triangleCount}};
            } else if(action=="animation") {
                int index=findObject(); if(index<0) throw std::runtime_error("Scene object not found"); auto& o=objects[index];
                const std::string operation=request.value("operation",std::string{});
                if(operation=="add_key") { float t=request.value("time",currentFrame/30.0f); AddTransformKey(o,t); currentFrame=(int)std::round(t*30.0f); SaveScene(project,objects); response={{"ok",true},{"keys",o.animationKeys.size()},{"time",t}}; }
                else if(operation=="play") { animationPlaying=true; animationClock=currentFrame/30.0f; response={{"ok",true},{"playing",true}}; }
                else if(operation=="stop") { animationPlaying=false; response={{"ok",true},{"playing",false}}; }
                else if(operation=="seek") { animationPlaying=false; float t=std::max(0.0f,request.value("time",0.0f)); currentFrame=(int)std::round(t*30.0f); SampleTransform(o,t); SampleRig(o,t); response={{"ok",true},{"frame",currentFrame},{"time",t}}; }
                else throw std::runtime_error("Animation operation must be add_key, play, stop or seek");
            } else if(action=="camera") {
                if(request.contains("position")) camera.position=vectorFrom("position",camera.position);
                if(request.contains("target")) camera.target=vectorFrom("target",camera.target);
                response={{"ok",true},{"cameraPosition",{camera.position.x,camera.position.y,camera.position.z}},{"cameraTarget",{camera.target.x,camera.target.y,camera.target.z}}};
            } else if(action=="viewport") {
                response={{"ok",true},{"width",GetScreenWidth()},{"height",GetScreenHeight()},{"cameraPosition",{camera.position.x,camera.position.y,camera.position.z}},{"cameraTarget",{camera.target.x,camera.target.y,camera.target.z}},{"selected",selected>=0&&selected<(int)objects.size()?objects[selected].id:""}};
            } else throw std::runtime_error("Unknown live editor action");
        } catch(const std::exception& e) { response={{"ok",false},{"error",e.what()}}; }
        response["requestId"]=request.value("requestId",std::string{});
        const auto temp=liveResponsePath.string()+".tmp";
        { std::ofstream out(temp); out<<response.dump(); }
        std::error_code ec; std::filesystem::rename(temp,liveResponsePath,ec);
        if(ec) { std::filesystem::remove(liveResponsePath,ec); std::filesystem::rename(temp,liveResponsePath,ec); }
    };
    while (!WindowShouldClose()) {
        processLiveRequest();
        std::error_code changedSceneError;
        auto latestSceneWrite=std::filesystem::last_write_time(activeSceneFile,changedSceneError);
        if (!changedSceneError && latestSceneWrite!=observedSceneWrite) {
            LoadScene(project,objects);
            observedSceneWrite=latestSceneWrite;
            selected=objects.empty()?-1:std::clamp(selected,0,(int)objects.size()-1);
            selectedVertex=-1;
            selectedFace=-1;
            status="Scene reloaded from an external Lino edit";
        }
        Vector2 mouse=GetMousePosition();
        int w=GetScreenWidth(),h=GetScreenHeight();
        Rectangle left{0,48,236,(float)h-76};
        Rectangle right{(float)w-270,48,270,(float)h-76};
        Rectangle viewportBounds{236,80,(float)w-506,(float)h-108};
        if (IsMouseButtonDown(MOUSE_BUTTON_RIGHT) && CheckCollisionPointRec(mouse,viewportBounds)) UpdateCamera(&camera,CAMERA_ORBITAL);
        float wheel=GetMouseWheelMove();
        if (wheel!=0 && CheckCollisionPointRec(mouse,viewportBounds)) {
            Vector3 direction=Vector3Normalize(Vector3Subtract(camera.position,camera.target));
            camera.position=Vector3Add(camera.target,Vector3Scale(direction,std::max(1.5f,Vector3Distance(camera.position,camera.target)-wheel*1.25f)));
        }
        if (IsMouseButtonPressed(MOUSE_BUTTON_LEFT) && CheckCollisionPointRec(mouse,viewportBounds) && !meshEdit) {
            Ray pickRay=GetMouseRay(mouse,camera);
            float nearest=1000000.0f;
            int picked=-1;
            for (int i=0;i<(int)objects.size();i++) if(objects[i].visible) {
                RayCollision hit=GetRayCollisionBox(pickRay,GetModelBoundingBox(objects[i].model));
                if(hit.hit && hit.distance<nearest) { nearest=hit.distance; picked=i; }
            }
            if(picked>=0) {
                selected=picked;
                draggingObject=true;
                RayCollision ground=IntersectHorizontalPlane(pickRay,0.0f);
                if(ground.hit) dragOffset=Vector3Subtract(objects[selected].position,ground.point);
            }
        }
        if (IsMouseButtonReleased(MOUSE_BUTTON_LEFT)) draggingObject=false;
        if (draggingObject && selected>=0 && selected<(int)objects.size() && CheckCollisionPointRec(mouse,viewportBounds)) {
            Ray dragRay=GetMouseRay(mouse,camera);
            RayCollision ground=IntersectHorizontalPlane(dragRay,0.0f);
            if(ground.hit) { objects[selected].position.x=ground.point.x+dragOffset.x; objects[selected].position.z=ground.point.z+dragOffset.z; }
        }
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
        if (IsKeyPressed(KEY_TAB)) { meshEdit=!meshEdit; rigMode=false; selectedVertex=-1; status=meshEdit?"Mesh editing enabled":"Object editing enabled"; }
        if (IsKeyPressed(KEY_B)&&!meshEdit&&selected>=0&&selected<(int)objects.size()) { rigMode=!rigMode; if(rigMode&&objects[selected].rig.empty()) AddHumanoidRig(objects[selected]); selectedBone=std::clamp(selectedBone,0,std::max(0,(int)objects[selected].rig.size()-1)); status=rigMode?"Rig editing enabled":"Rig editing disabled"; }
        if(rigMode&&selected>=0&&selected<(int)objects.size()&&!objects[selected].rig.empty()) {
            auto& bones=objects[selected].rig;
            if(IsKeyPressed(KEY_LEFT_BRACKET)) selectedBone=(selectedBone+(int)bones.size()-1)%(int)bones.size();
            if(IsKeyPressed(KEY_RIGHT_BRACKET)) selectedBone=(selectedBone+1)%(int)bones.size();
            auto& bone=bones[selectedBone]; float boneStep=IsKeyDown(KEY_LEFT_SHIFT)?0.1f:0.025f;
            if(IsKeyDown(KEY_LEFT)) bone.rotation.z-=boneStep; if(IsKeyDown(KEY_RIGHT)) bone.rotation.z+=boneStep;
            if(IsKeyDown(KEY_UP)) bone.rotation.x-=boneStep; if(IsKeyDown(KEY_DOWN)) bone.rotation.x+=boneStep;
            if(IsKeyPressed(KEY_K)) { AddBoneKey(bone,(float)currentFrame/30.0f); status="Bone keyframe added"; }
        }
        if (IsKeyPressed(KEY_K)&&selected>=0&&selected<(int)objects.size()) { AddTransformKey(objects[selected],(float)currentFrame/30.0f); status="Transform keyframe added"; }
        if (IsKeyPressed(KEY_SPACE)) { animationPlaying=!animationPlaying; animationClock=(float)currentFrame/30.0f; }
        if (IsKeyPressed(KEY_COMMA)) { animationPlaying=false; currentFrame=std::max(0,currentFrame-1); if(selected>=0&&selected<(int)objects.size()) { SampleTransform(objects[selected],(float)currentFrame/30.0f); SampleRig(objects[selected],(float)currentFrame/30.0f); } }
        if (IsKeyPressed(KEY_PERIOD)) { animationPlaying=false; currentFrame++; if(selected>=0&&selected<(int)objects.size()) SampleTransform(objects[selected],(float)currentFrame/30.0f); }
        if (animationPlaying&&selected>=0&&selected<(int)objects.size()) {
            animationClock+=GetFrameTime();
            if(!objects[selected].animationKeys.empty()&&animationClock>=objects[selected].animationKeys.back().time) { animationClock=objects[selected].animationKeys.back().time; animationPlaying=false; }
            currentFrame=(int)std::floor(animationClock*30.0f);
            SampleTransform(objects[selected],animationClock);
            SampleRig(objects[selected],animationClock);
        }
        if (meshEdit && selected>=0 && selected<(int)objects.size() && objects[selected].model.meshCount>0) {
            SceneObject& object=objects[selected];
            Mesh& mesh=object.model.meshes[0];
            if (IsMouseButtonPressed(MOUSE_BUTTON_LEFT) && mouse.x>236 && mouse.x<w-270 && mouse.y>80 && mouse.y<h-35) {
                float closestFace=1000000.0f; selectedFace=-1;
                Ray faceRay=GetMouseRay(mouse,camera);
                for (int triangle=0;triangle<mesh.triangleCount;triangle++) {
                    Vector3 a=VertexWorld(object,MeshTriangleIndex(mesh,triangle,0));
                    Vector3 b=VertexWorld(object,MeshTriangleIndex(mesh,triangle,1));
                    Vector3 c=VertexWorld(object,MeshTriangleIndex(mesh,triangle,2));
                    RayCollision hit=GetRayCollisionTriangle(faceRay,a,b,c);
                    if(hit.hit&&hit.distance<closestFace){closestFace=hit.distance;selectedFace=triangle;}
                }
                float closest=16.0f;
                selectedVertex=-1;
                for (int i=0;i<mesh.vertexCount;i++) {
                    Vector2 point=GetWorldToScreen(VertexWorld(object,i),camera);
                    float distance=Vector2Distance(point,mouse);
                    if (distance<closest) { closest=distance; selectedVertex=i; }
                }
            }
            if (selectedVertex>=0) {
                float delta=IsKeyDown(KEY_LEFT_SHIFT)?0.0025f:0.025f;
                bool changed=false;
                if (IsKeyPressed(KEY_UP)||IsKeyPressed(KEY_RIGHT)) { mesh.vertices[selectedVertex*3+axis]+=delta; changed=true; }
                if (IsKeyPressed(KEY_DOWN)||IsKeyPressed(KEY_LEFT)) { mesh.vertices[selectedVertex*3+axis]-=delta; changed=true; }
                if (changed) RefreshMesh(object);
            }
        }
        if (meshEdit && selected>=0 && selected<(int)objects.size()) {
            if (IsKeyPressed(KEY_E)) { status=ExtrudeFace(objects[selected],selectedFace,0.25f)?"Face extruded":"Select a face first"; selectedFace=-1; selectedVertex=-1; }
            if (IsKeyPressed(KEY_I)) { status=InsetFace(objects[selected],selectedFace,0.72f)?"Face inset":"Select a face first"; selectedFace=-1; selectedVertex=-1; }
            if (IsKeyPressed(KEY_U)) { status=SubdivideMesh(objects[selected])?"Mesh subdivided":"Subdivision unavailable"; selectedFace=-1; selectedVertex=-1; }
            if (IsKeyPressed(KEY_B)) { status=BevelFace(objects[selected],selectedFace,0.18f,0.035f)?"Face bevelled":"Select a face first"; selectedFace=-1; selectedVertex=-1; }
            if (IsKeyPressed(KEY_P)) { status=GeneratePlanarUV(objects[selected])?"Planar UVs generated":"UV generation unavailable"; }
        }
        if (IsKeyPressed(KEY_DELETE) && selected>=0 && selected<(int)objects.size()) {
            UnloadModel(objects[selected].model);
            objects.erase(objects.begin()+selected);
            selected=objects.empty()?-1:std::clamp(selected,0,(int)objects.size()-1);
        }
        if (IsKeyPressed(KEY_D) && selected>=0 && selected<(int)objects.size()) {
            SceneObject copy=objects[selected];
            copy.name+=" Copy";
            copy.position.x+=0.7f;
            copy.model=!copy.assetPath.empty()?LoadModel((project/copy.assetPath).string().c_str()):MakeModel(copy.type);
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
        if (IsKeyPressed(KEY_F5)) { SaveScene(project,objects); observedSceneWrite=std::filesystem::last_write_time(activeSceneFile,sceneTimeError); status="Scene saved"; }
        if (IsKeyPressed(KEY_F1)) showHelp=!showHelp;
        if (IsFileDropped()) {
            FilePathList dropped=LoadDroppedFiles();
            for (unsigned int i=0;i<dropped.count;i++) importAsset(std::filesystem::path(dropped.paths[i]));
            UnloadDroppedFiles(dropped);
        }
        if (IsKeyPressed(KEY_F6) && selected>=0 && selected<(int)objects.size()) {
            std::filesystem::create_directories(project/"Assets"/"Models");
            std::string file=(project/"Assets"/"Models"/(objects[selected].name+".obj")).string();
            if (ExportMesh(objects[selected].model.meshes[0],file.c_str())) {
                objects[selected].type="Imported";
                objects[selected].assetPath=std::filesystem::relative(file,project).generic_string();
                objects[selected].meshDirty=false;
                status="Exported "+file;
            } else status="OBJ export failed";
        }
        BeginDrawing();
        ClearBackground({218,220,223,255});
        DrawRectangle(0,0,w,48,{242,243,245,255});
        DrawText("LINO",16,13,22,{55,60,68,255});
        DrawText("STUDIO",77,17,14,LIGHTGRAY);
        DrawText(projectText.c_str(),180,18,12,GRAY);
        const char* toolbarLabels[]={"SAVE","ADD CUBE","ADD SPHERE","HELP"};
        for(int ti=0;ti<4;ti++) {
            Rectangle button{(float)w-430+ti*102.0f,8,94,32};
            bool hovered=Hit(button,mouse);
            DrawRectangleRec(button,hovered?Color{205,211,220,255}:Color{225,228,232,255});
            DrawText(toolbarLabels[ti],(int)button.x+9,(int)button.y+10,10,RAYWHITE);
            if(hovered&&IsMouseButtonPressed(MOUSE_BUTTON_LEFT)) {
                if(ti==0) { SaveScene(project,objects); observedSceneWrite=std::filesystem::last_write_time(activeSceneFile,sceneTimeError); status="Scene saved"; }
                if(ti==1) { AddObject(objects,"Cube"); selected=(int)objects.size()-1; status="Cube added"; }
                if(ti==2) { AddObject(objects,"Sphere"); selected=(int)objects.size()-1; status="Sphere added"; }
                if(ti==3) showHelp=!showHelp;
            }
        }
        DrawRectangle(0,48,236,h-76,{238,239,241,255});
        DrawText("SCENE HIERARCHY",14,64,13,SKYBLUE);
        DrawLine(12,86,224,86,{63,75,94,255});
        for (int i=0;i<(int)objects.size();i++) {
            Rectangle row{8,96+i*29.0f,218,26};
            if (Hit(row,mouse) && IsMouseButtonPressed(MOUSE_BUTTON_LEFT)) selected=i;
            DrawRectangleRec(row,i==selected?Color{202,211,222,255}:Color{229,231,234,255});
            DrawText(objects[i].name.c_str(),18,(int)row.y+6,12,i==selected?RAYWHITE:LIGHTGRAY);
        }
        DrawText("CREATE",14,h-164,12,SKYBLUE);
        const char* names[]={"Cube","Sphere","Cylinder","Cone","Torus","Plane"};
        for (int i=0;i<6;i++) {
            Rectangle b{10+(i%2)*108.0f,h-142+(i/2)*31.0f,102,26};
            DrawRectangleRec(b,Hit(b,mouse)?Color{205,211,220,255}:Color{224,227,231,255});
            DrawText(names[i],(int)b.x+8,(int)b.y+7,11,RAYWHITE);
            if (Hit(b,mouse)&&IsMouseButtonPressed(MOUSE_BUTTON_LEFT)) { AddObject(objects,names[i]); selected=(int)objects.size()-1; }
        }
        DrawRectangle(w-270,48,270,h-76,{238,239,241,255});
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
            DrawText("Drop any file type to import",w-252,420,10,GRAY);
            DrawText("TAB: mesh edit mode",w-252,439,10,GRAY);
            DrawText("E: extrude   I: inset",w-252,458,10,GRAY);
            DrawText("U: subdivide   B: bevel",w-252,477,10,GRAY);
            DrawText("P: generate planar UVs",w-252,496,10,GRAY);
            DrawText(TextFormat("Selected face: %d",selectedFace),w-252,514,10,selectedFace>=0?YELLOW:GRAY);
            DrawText("RIG / SKELETON",w-252,536,11,SKYBLUE);
            DrawText(TextFormat("Bones: %d  Selected: %s",(int)o.rig.size(),o.rig.empty()?"none":o.rig[std::clamp(selectedBone,0,(int)o.rig.size()-1)].name.c_str()),w-252,554,10,LIGHTGRAY);
            DrawText("B: rig mode  [ / ]: select bone",w-252,571,10,GRAY);
            DrawText("Arrows: rotate bone  K: key bone",w-252,588,10,GRAY);
            DrawText(TextFormat("Retarget mappings: %d",(int)o.retargetMap.size()),w-252,605,10,LIGHTGRAY);
            DrawText("ANIMATION",w-252,626,11,SKYBLUE);
            DrawText(TextFormat("Frame %d  Time %.2fs",currentFrame,currentFrame/30.0f),w-252,646,10,LIGHTGRAY);
            DrawText(TextFormat("Object keys: %d",(int)o.animationKeys.size()),w-252,664,10,LIGHTGRAY);
            DrawText("K: object key outside rig mode",w-252,682,10,GRAY);
            DrawText(", / . : previous / next frame",w-252,700,10,GRAY);
        }
        int viewportX=236,viewportW=std::max(1,w-506);
        int viewportTop=80,viewportHeight=std::max(1,h-108);
        DrawRectangle(viewportX,viewportTop,viewportW,viewportHeight,{190,194,199,255});
        BeginScissorMode(viewportX,viewportTop,viewportW,viewportHeight);
        BeginMode3D(camera);
        if (showGrid) DrawGrid(40,1.0f);
        for (int i=0;i<(int)objects.size();i++) {
            auto& o=objects[i];
            if (o.visible) {
                Matrix baseTransform=o.model.transform;
                o.model.transform=MatrixMultiply(baseTransform,MatrixRotateXYZ(o.rotation));
                DrawModelEx(o.model,o.position,{0,1,0},0,o.scale,o.color);
                o.model.transform=baseTransform;
            }
            if (i==selected) {
                if(rigMode) for(int bi=0;bi<(int)o.rig.size();bi++) {
                    const auto& bone=o.rig[bi];
                    Vector3 head=Vector3Add(o.position,RotateBonePoint(bone.head,bone.head,bone.rotation));
                    Vector3 tail=Vector3Add(o.position,RotateBonePoint(bone.tail,bone.head,bone.rotation));
                    DrawLine3D(head,tail,bi==selectedBone?ORANGE:SKYBLUE);
                    DrawSphere(head,bi==selectedBone?0.065f:0.04f,bi==selectedBone?YELLOW:WHITE);
                    DrawSphere(tail,0.035f,WHITE);
                }
                if (meshEdit && o.model.meshCount>0) {
                    for (int vertex=0;vertex<o.model.meshes[0].vertexCount;vertex++) {
                        Vector2 point=GetWorldToScreen(VertexWorld(o,vertex),camera);
                        DrawCircleV(point,vertex==selectedVertex?7.0f:3.5f,vertex==selectedVertex?ORANGE:YELLOW);
                    }
                }
                Vector3 p=o.position;
                BoundingBox bounds=GetModelBoundingBox(o.model); bounds.min=Vector3Add(bounds.min,p); bounds.max=Vector3Add(bounds.max,p); DrawBoundingBox(bounds,YELLOW);
                DrawLine3D(p,Vector3Add(p,{1.0f,0,0}),RED);
                DrawLine3D(p,Vector3Add(p,{0,1.0f,0}),GREEN);
                DrawLine3D(p,Vector3Add(p,{0,0,1.0f}),BLUE);
            }
        }
        EndMode3D();
        EndScissorMode();
        DrawRectangle(viewportX,48,viewportW,32,{32,40,54,220});
        DrawText("VIEWPORT   |   RIGHT MOUSE: ORBIT   |   WHEEL: ZOOM",viewportX+12,58,10,LIGHTGRAY);
        DrawRectangle(236,h-28,w-506,28,{25,31,43,255});
        DrawText(status.c_str(),250,h-20,10,GREEN);
        DrawText(meshEdit?"MESH EDIT  E EXTRUDE  I INSET  B BEVEL  U SUBDIVIDE  P UV":mode==0?"MOVE  (G)":mode==1?"ROTATE  (R)":"SCALE  (S)",w-490,h-20,10,SKYBLUE);
        if(rigMode&&selected>=0&&selected<(int)objects.size()) {
            DrawRectangle(246,88,300,58,{20,27,39,230});
            DrawText("SKELETON EDIT MODE",258,98,12,SKYBLUE);
            DrawText("B exit  [ ] select bone  arrows rotate  K key",258,120,10,RAYWHITE);
        }
        if (showHelp) {
            DrawRectangle(w/2-270,h/2-170,540,340,{16,20,29,245});
            DrawText("LINO STUDIO SHORTCUTS",w/2-240,h/2-140,20,RAYWHITE);
            DrawText("1-6 Create primitives     G/R/S Move Rotate Scale",w/2-240,h/2-94,13,LIGHTGRAY);
            DrawText("X/Y/Z Select axis         Arrows transform selected object",w/2-240,h/2-64,13,LIGHTGRAY);
            DrawText("Shift: fine movement      D duplicate      Delete remove",w/2-240,h/2-34,13,LIGHTGRAY);
            DrawText("C material color          F5 save scene    F6 export OBJ",w/2-240,h/2-4,13,LIGHTGRAY);
            DrawText("Right mouse orbit          F1 close help",w/2-240,h/2+26,13,LIGHTGRAY);
            DrawText("TAB mesh mode: click vertices to move; click faces to select.",w/2-240,h/2+56,12,LIGHTGRAY);
            DrawText("E extrude face   I inset face   U subdivide selected mesh.",w/2-240,h/2+76,12,LIGHTGRAY);
            DrawText("Drop any file: models, images, audio, video, code or data.",w/2-240,h/2+96,12,LIGHTGRAY);
            DrawText("Save creates Scenes/Main.luqscene in the project folder.",w/2-240,h/2+116,12,SKYBLUE);
        }
        EndDrawing();
    }
    SaveScene(project,objects);
    for (auto& o:objects) UnloadModel(o.model);
    std::error_code liveCleanupError;
    std::filesystem::remove(liveStatusPath,liveCleanupError);
    std::filesystem::remove(liveRequestPath,liveCleanupError);
    std::filesystem::remove(liveResponsePath,liveCleanupError);
    CloseWindow();
    return 0;
}
