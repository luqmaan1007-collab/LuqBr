#include "luq/Animation.hpp"
#include <algorithm>
#include <cmath>

namespace luq {
namespace {
Quat normalized(Quat q) {
    float n=std::sqrt(q.x*q.x+q.y*q.y+q.z*q.z+q.w*q.w);
    if(n<1e-7f) return {};
    return {q.x/n,q.y/n,q.z/n,q.w/n};
}
Quat slerp(Quat a,Quat b,float t) {
    a=normalized(a); b=normalized(b);
    float d=a.x*b.x+a.y*b.y+a.z*b.z+a.w*b.w;
    if(d<0){b={-b.x,-b.y,-b.z,-b.w};d=-d;}
    if(d>0.9995f) return normalized({a.x+(b.x-a.x)*t,a.y+(b.y-a.y)*t,a.z+(b.z-a.z)*t,a.w+(b.w-a.w)*t});
    float theta=std::acos(std::clamp(d,-1.0f,1.0f));
    float s=std::sin(theta);
    float wa=std::sin((1-t)*theta)/s, wb=std::sin(t*theta)/s;
    return normalized({a.x*wa+b.x*wb,a.y*wa+b.y*wb,a.z*wa+b.z*wb,a.w*wa+b.w*wb});
}
Mat4 multiply(const Mat4& a,const Mat4& b) {
    Mat4 r{};
    for(int c=0;c<4;++c) for(int row=0;row<4;++row)
        for(int k=0;k<4;++k) r.v[c*4+row]+=a.v[k*4+row]*b.v[c*4+k];
    return r;
}
Mat4 matrix(const JointPose& p) {
    auto q=normalized(p.rotation);
    float x=q.x,y=q.y,z=q.z,w=q.w;
    Mat4 m{};
    m.v[0]=(1-2*y*y-2*z*z)*p.scale.x; m.v[1]=(2*x*y+2*z*w)*p.scale.x; m.v[2]=(2*x*z-2*y*w)*p.scale.x;
    m.v[4]=(2*x*y-2*z*w)*p.scale.y; m.v[5]=(1-2*x*x-2*z*z)*p.scale.y; m.v[6]=(2*y*z+2*x*w)*p.scale.y;
    m.v[8]=(2*x*z+2*y*w)*p.scale.z; m.v[9]=(2*y*z-2*x*w)*p.scale.z; m.v[10]=(1-2*x*x-2*y*y)*p.scale.z;
    m.v[12]=p.translation.x; m.v[13]=p.translation.y; m.v[14]=p.translation.z; m.v[15]=1;
    return m;
}
JointPose sample(const JointTrack& track,float time) {
    if(track.keys.empty()) return {};
    if(time<=track.keys.front().time) return track.keys.front().pose;
    if(time>=track.keys.back().time) return track.keys.back().pose;
    auto upper=std::upper_bound(track.keys.begin(),track.keys.end(),time,[](float t,const AnimationKey& k){return t<k.time;});
    const auto& b=*upper; const auto& a=*(upper-1);
    float span=std::max(1e-7f,b.time-a.time),t=std::clamp((time-a.time)/span,0.0f,1.0f);
    JointPose p;
    p.translation={a.pose.translation.x+(b.pose.translation.x-a.pose.translation.x)*t,a.pose.translation.y+(b.pose.translation.y-a.pose.translation.y)*t,a.pose.translation.z+(b.pose.translation.z-a.pose.translation.z)*t};
    p.scale={a.pose.scale.x+(b.pose.scale.x-a.pose.scale.x)*t,a.pose.scale.y+(b.pose.scale.y-a.pose.scale.y)*t,a.pose.scale.z+(b.pose.scale.z-a.pose.scale.z)*t};
    p.rotation=slerp(a.pose.rotation,b.pose.rotation,t);
    return p;
}
}
bool Skeleton::validHierarchy() const noexcept {
    for(std::size_t i=0;i<joints.size();++i) {
        auto p=joints[i].parent;
        if(p>=static_cast<std::int32_t>(i)||p< -1) return false;
    }
    return true;
}
void Animator::play(const AnimationClip* clip,bool loop) noexcept {
    clip_=clip;loop_=loop;time_=0;
    if(skeleton_) skinMatrices_.assign(skeleton_->joints.size(),Mat4::identity());
}
void Animator::update(float dt) {
    if(!skeleton_||!clip_||clip_->duration<=0||!skeleton_->validHierarchy()) return;
    time_+=std::max(0.0f,dt);
    if(loop_) time_=std::fmod(time_,clip_->duration); else time_=std::min(time_,clip_->duration);
    std::vector<JointPose> poses;
    poses.reserve(skeleton_->joints.size());
    for(const auto& joint:skeleton_->joints) poses.push_back({joint.bindLocal.position,joint.bindLocal.rotation,joint.bindLocal.scale});
    for(const auto& track:clip_->tracks) if(track.joint<poses.size()&&!track.keys.empty()) poses[track.joint]=sample(track,time_);
    std::vector<Mat4> world(skeleton_->joints.size(),Mat4::identity());
    skinMatrices_.resize(skeleton_->joints.size());
    for(std::size_t i=0;i<skeleton_->joints.size();++i) {
        Mat4 local=matrix(poses[i]);
        auto parent=skeleton_->joints[i].parent;
        world[i]=parent<0?local:multiply(world[static_cast<std::size_t>(parent)],local);
        skinMatrices_[i]=multiply(world[i],skeleton_->joints[i].inverseBind);
    }
}
}
