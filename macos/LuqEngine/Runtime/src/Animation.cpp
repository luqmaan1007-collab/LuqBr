#include "luq/Animation.hpp"
#include <algorithm>
#include <cmath>

namespace luq {
bool Skeleton::validHierarchy() const noexcept {
    for(std::size_t i=0;i<joints.size();++i) {
        auto p=joints[i].parent;
        if(p>=static_cast<std::int32_t>(joints.size())||p==static_cast<std::int32_t>(i)) return false;
    }
    return true;
}
void Animator::play(const AnimationClip* clip,bool loop) noexcept {clip_=clip;loop_=loop;time_=0;if(skeleton_)skinMatrices_.assign(skeleton_->joints.size(),Mat4::identity());}
void Animator::update(float dt) {
    if(!skeleton_||!clip_||clip_->duration<=0||!skeleton_->validHierarchy()) return;
    time_+=std::max(0.0f,dt);
    if(loop_) time_=std::fmod(time_,clip_->duration); else time_=std::min(time_,clip_->duration);
    skinMatrices_.assign(skeleton_->joints.size(),Mat4::identity());
}
}
