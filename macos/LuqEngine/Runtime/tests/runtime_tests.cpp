#include "luq/Cloth.hpp"
#include "luq/Animation.hpp"
#include "luq/Backend.hpp"
#include <cassert>
#include <cmath>
int main(){
 luq::Cloth cloth({12,12,0.04f});auto before=cloth.vertices().front().position;for(int i=0;i<30;++i)cloth.step(1.0f/60.0f);
 assert(cloth.vertices().size()==144);assert(std::abs(cloth.vertices().front().position.y-before.y)<0.00001f);assert(cloth.wrinkleEnergy()>=0.0f);
 luq::Cloth colliders({8,8,0.05f});colliders.setColliders({luq::ClothCollider::sphere({0.10f,1.35f,0},0.12f),luq::ClothCollider::capsule({0.25f,1.1f,0},{0.25f,1.4f,0},0.08f)});for(int i=0;i<10;++i)colliders.step(1.0f/60.0f,10);
 for(const auto& v:colliders.vertices()){auto p=v.position;float d=std::sqrt((p.x-0.10f)*(p.x-0.10f)+(p.y-1.35f)*(p.y-1.35f)+p.z*p.z);assert(d>0.10f);}
 luq::ClothTriangle a{{-1,0,0.01f},{1,0,0.01f},{1,2,0.01f},{0,0,1}},b{{-1,0,0.01f},{1,2,0.01f},{-1,2,0.01f},{0,0,1}};
 luq::Cloth mesh({8,8,0.05f});mesh.setTriangleColliders({a,b});mesh.step(1.0f/60.0f,2);for(const auto& v:mesh.vertices())assert(v.position.z < -0.012f);
 assert(luq::queryBackend(luq::GraphicsAPI::Metal).api==luq::GraphicsAPI::Metal);assert(luq::queryBackend(luq::GraphicsAPI::Vulkan).api==luq::GraphicsAPI::Vulkan);
 luq::Skeleton skeleton;skeleton.joints.push_back({"root",-1,{},luq::Mat4::identity()});luq::AnimationClip clip;clip.name="walk";clip.duration=1.0f;luq::JointTrack track;track.joint=0;
 track.keys.push_back({0.0f,{{0,0,0},{0,0,0,1},{1,1,1}}});track.keys.push_back({1.0f,{{2,0,0},{0,0,0,1},{1,1,1}}});clip.tracks.push_back(track);
 luq::Animator animator(&skeleton);animator.play(&clip);animator.update(0.25f);assert(std::abs(animator.time()-0.25f)<0.0001f);assert(animator.skinMatrices().size()==1);assert(std::abs(animator.skinMatrices()[0].v[12]-0.5f)<0.0001f);
 return 0;
}
