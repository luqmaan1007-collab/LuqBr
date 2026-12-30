#include "luq/Cloth.hpp"
#include "luq/Animation.hpp"
#include "luq/Backend.hpp"
#include "luq/Physics.hpp"
#include "luq/Audio.hpp"
#include <cassert>
#include <cmath>
int main(){
 luq::Cloth cloth({12,12,0.04f});auto before=cloth.vertices().front().position;for(int i=0;i<30;++i)cloth.step(1.0f/60.0f);
 assert(cloth.vertices().size()==144);assert(std::abs(cloth.vertices().front().position.y-before.y)<0.00001f);assert(cloth.wrinkleEnergy()>=0.0f);
 luq::Cloth colliders({8,8,0.05f});colliders.setColliders({luq::ClothCollider::sphere({0.10f,1.35f,0},0.12f),luq::ClothCollider::capsule({0.25f,1.1f,0},{0.25f,1.4f,0},0.08f)});for(int i=0;i<10;++i)colliders.step(1.0f/60.0f,10);
 for(const auto& v:colliders.vertices()){auto p=v.position;float d=std::sqrt((p.x-0.10f)*(p.x-0.10f)+(p.y-1.35f)*(p.y-1.35f)+p.z*p.z);assert(d>0.10f);}
 luq::ClothTriangle ta{{-1,0,0.01f},{1,0,0.01f},{1,2,0.01f},{0,0,1}},tb{{-1,0,0.01f},{1,2,0.01f},{-1,2,0.01f},{0,0,1}};
 luq::Cloth mesh({8,8,0.05f});mesh.setTriangleColliders({ta,tb});mesh.step(1.0f/60.0f,2);
 for(std::size_t i=8;i<mesh.vertices().size();++i)assert(mesh.vertices()[i].position.z < -0.002f);
 assert(luq::queryBackend(luq::GraphicsAPI::Metal).api==luq::GraphicsAPI::Metal);assert(luq::queryBackend(luq::GraphicsAPI::Vulkan).api==luq::GraphicsAPI::Vulkan);
 luq::Skeleton skeleton;skeleton.joints.push_back({"root",-1,{},luq::Mat4::identity()});luq::AnimationClip clip;clip.name="walk";clip.duration=1.0f;luq::JointTrack track;track.joint=0;
 track.keys.push_back({0.0f,{{0,0,0},{0,0,0,1},{1,1,1}}});track.keys.push_back({1.0f,{{2,0,0},{0,0,0,1},{1,1,1}}});clip.tracks.push_back(track);
 luq::Animator animator(&skeleton);animator.play(&clip);animator.update(0.25f);assert(std::abs(animator.time()-0.25f)<0.0001f);assert(animator.skinMatrices().size()==1);assert(std::abs(animator.skinMatrices()[0].v[12]-0.5f)<0.0001f);
 auto backend=luq::createGraphicsBackend(luq::GraphicsAPI::Metal);
 if(backend&&backend->initialize()){
  auto vb=backend->createBuffer(sizeof(luq::GpuSkinVertex),true),jb=backend->createBuffer(sizeof(luq::Mat4),true);
  luq::GpuSkinVertex vertex{{1,0,0,1},{0,1,0,0},{0,0,0,0},{1,0,0,0}};luq::Mat4 joint=luq::Mat4::identity();joint.v[12]=2;
  assert(backend->upload(vb,&vertex,sizeof(vertex)));assert(backend->upload(jb,&joint,sizeof(joint)));assert(backend->dispatchSkinning(vb,jb,1,1));
  luq::GpuSkinVertex skinned{};assert(backend->readback(vb,&skinned,sizeof(skinned)));assert(std::abs(skinned.position[0]-3.0f)<0.001f);
  backend->destroyBuffer(vb);backend->destroyBuffer(jb);
  auto p=backend->createBuffer(3*sizeof(luq::GpuClothParticle),true),scratch=backend->createBuffer(3*sizeof(luq::GpuClothParticle),true);
  luq::GpuClothParticle particles[3]={{{0,0,0,1},{0,0,0,1},{0,1,0,0}},{{10,0,0,1},{10,0,0,1},{0,1,0,0}},{{0.01f,0,0,1},{0.01f,0,0,1},{0,1,0,0}}};
  assert(backend->upload(p,particles,sizeof(particles)));assert(backend->dispatchClothSelfCollision(p,scratch,3,3,1,0.1f,false));
  luq::GpuClothParticle separated[3]{};assert(backend->readback(scratch,separated,sizeof(separated)));assert(std::abs(separated[0].position[0]-separated[2].position[0])>0.19f);
  backend->destroyBuffer(p);backend->destroyBuffer(scratch);
  auto cp=backend->createBuffer(sizeof(luq::GpuClothParticle),true),tb=backend->createBuffer(sizeof(luq::GpuClothTriangle),true);
  luq::GpuClothParticle particle{{0,0,0,1},{0,0,0,1},{0,1,0,0}};
  luq::GpuClothTriangle triangle{{-1,-1,0.01f,1},{1,-1,0.01f,1},{0,1,0.01f,1},{0,0,1,0}};
  assert(backend->upload(cp,&particle,sizeof(particle)));assert(backend->upload(tb,&triangle,sizeof(triangle)));
  assert(backend->dispatchClothTriangleCollision(cp,tb,1,1,1,0.02f,false));luq::GpuClothParticle corrected{};assert(backend->readback(cp,&corrected,sizeof(corrected)));assert(corrected.position[2]<-0.009f);
  backend->destroyBuffer(cp);backend->destroyBuffer(tb);
 }
 luq::PhysicsWorld physics;
 luq::RigidBody ground;ground.collider=luq::Collider::plane({0,1,0});ground.isStatic=true;physics.addBody(ground);
 luq::RigidBody ball;ball.transform.position={0,2,0};ball.collider=luq::Collider::sphere(0.5f);auto ballId=physics.addBody(ball);
 for(int i=0;i<600;i++)physics.step(1.0f/120.0f);
 const auto* settled=physics.body(ballId);assert(settled);assert(settled->transform.position.y>0.48f);assert(settled->transform.position.y<0.53f);
 luq::RigidBody second;second.transform.position={0.8f,0.5f,0};second.collider=luq::Collider::sphere(0.5f);auto secondId=physics.addBody(second);
 physics.step(1.0f/60.0f);assert(physics.body(secondId)->transform.position.x>0.8f);
 assert(physics.removeBody(secondId));assert(physics.body(secondId)==nullptr);
 luq::PhysicsWorld boxes({0,0,0});luq::RigidBody wall;wall.collider=luq::Collider::box({1,1,1});wall.isStatic=true;boxes.addBody(wall);
 luq::RigidBody sphere;sphere.transform.position={1.2f,0,0};sphere.collider=luq::Collider::sphere(0.5f);auto sphereId=boxes.addBody(sphere);boxes.step(1.0f/60.0f);
 assert(boxes.body(sphereId)->transform.position.x>1.49f);
 luq::RigidBody fallingBox;fallingBox.transform.position={0,2,0};fallingBox.collider=luq::Collider::box({0.5f,0.5f,0.5f});auto fallingId=boxes.addBody(fallingBox);
 for(int i=0;i<120;i++)boxes.step(1.0f/60.0f);assert(boxes.body(fallingId)->transform.position.y>=0.49f);
 luq::AudioEngine audio;
 assert(!audio.initialized());
 assert(!audio.stop({1}));
 assert(!audio.pause({1}));
 assert(!audio.resume({1}));
 assert(!audio.setVolume({1},0.5f));
 assert(!audio.setPosition({1},{0,0,0}));
 assert(!audio.play("missing.wav"));
 return 0;
}
