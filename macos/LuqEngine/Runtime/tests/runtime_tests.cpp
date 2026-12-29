#include "luq/Cloth.hpp"
#include "luq/Animation.hpp"
#include <cassert>
#include <cmath>
int main() {
    luq::Cloth cloth({12,12,0.04f});
    auto before=cloth.vertices().front().position;
    for(int i=0;i<30;++i) cloth.step(1.0f/60.0f);
    assert(cloth.vertices().size()==144);
    assert(std::abs(cloth.vertices().front().position.y-before.y)<0.00001f);
    assert(cloth.wrinkleEnergy()>=0.0f);

    luq::Skeleton skeleton;
    skeleton.joints.push_back({"root",-1,{},luq::Mat4::identity()});
    luq::AnimationClip clip;
    clip.name="walk";
    clip.duration=1.0f;
    luq::JointTrack track;
    track.joint=0;
    track.keys.push_back({0.0f,{{0,0,0},{0,0,0,1},{1,1,1}}});
    track.keys.push_back({1.0f,{{2,0,0},{0,0,0,1},{1,1,1}}});
    clip.tracks.push_back(track);
    luq::Animator animator(&skeleton);
    animator.play(&clip);
    animator.update(0.25f);
    assert(std::abs(animator.time()-0.25f)<0.0001f);
    assert(animator.skinMatrices().size()==1);
    assert(std::abs(animator.skinMatrices()[0].v[12]-0.5f)<0.0001f);
    return 0;
}
