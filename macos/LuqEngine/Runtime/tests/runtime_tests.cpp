#include "luq/Cloth.hpp"
#include "luq/Animation.hpp"
#include "luq/Backend.hpp"
#include <cassert>
#include <cmath>
int main() {
    luq::Cloth cloth({12,12,0.04f});
    auto before=cloth.vertices().front().position;
    for(int i=0;i<30;++i) cloth.step(1.0f/60.0f);
    assert(cloth.vertices().size()==144);
    assert(std::abs(cloth.vertices().front().position.y-before.y)<0.00001f);
    assert(cloth.wrinkleEnergy()>=0.0f);
    luq::Cloth collisionCloth({8,8,0.05f});
    collisionCloth.setColliders({luq::ClothCollider::sphere({0.10f,1.35f,0.0f},0.12f),luq::ClothCollider::capsule({0.25f,1.1f,0.0f},{0.25f,1.4f,0.0f},0.08f)});
    for(int i=0;i<10;++i) collisionCloth.step(1.0f/60.0f,10);
    for(const auto& v:collisionCloth.vertices()) {
        auto p=v.position;
        float sphereDistance=std::sqrt((p.x-0.10f)*(p.x-0.10f)+(p.y-1.35f)*(p.y-1.35f)+p.z*p.z);
        assert(sphereDistance>0.10f);
    }
    assert(luq::queryBackend(luq::GraphicsAPI::Metal).api==luq::GraphicsAPI::Metal);
    assert(luq::queryBackend(luq::GraphicsAPI::Vulkan).api==luq::GraphicsAPI::Vulkan);
    luq::Skeleton skeleton;
    skeleton.joints.push_back({"root",-1,{},luq::Mat4::identity()});
    luq::AnimationClip clip;clip.name="walk";clip.duration=1.0f;
    luq::JointTrack track;track.joint=0;
    track.keys.push_back({0.0f,{{0,0,0},{0,0,0,1},{1,1,1}}});
    track.keys.push_back({1.0f,{{2,0,0},{0,0,0,1},{1,1,1}}});
    clip.tracks.push_back(track);
    luq::Animator animator(&skeleton);animator.play(&clip);animator.update(0.25f);
    assert(std::abs(animator.time()-0.25f)<0.0001f);
    assert(animator.skinMatrices().size()==1);
    assert(std::abs(animator.skinMatrices()[0].v[12]-0.5f)<0.0001f);

    struct alignas(16) GpuParticle { float position[4]; float previous[4]; float normal[4]; };
    for(auto api:{luq::GraphicsAPI::Metal,luq::GraphicsAPI::Vulkan,luq::GraphicsAPI::Direct3D12}) {
        auto backend=luq::createGraphicsBackend(api);
        if(!backend||!backend->initialize()) continue;
        auto buffer=backend->createBuffer(sizeof(GpuParticle),true);
        assert(buffer);
        GpuParticle particle{{0,1,0,1},{0,1,0,1},{0,1,0,0}};
        assert(backend->upload(buffer,&particle,sizeof(particle)));
        assert(backend->dispatchClothIntegration(buffer,1,1.0f/60.0f,0.0f,-9.81f,0.0f));
        GpuParticle result{};
        assert(backend->readback(buffer,&result,sizeof(result)));
        assert(result.position[1]<particle.position[1]);
        assert(std::abs(result.previous[1]-particle.position[1])<0.0001f);
        backend->destroyBuffer(buffer);
    }
    return 0;
}
