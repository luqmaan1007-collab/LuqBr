#pragma once
#include "Runtime.hpp"
#include <cstdint>
#include <string>
#include <vector>

namespace luq {
struct Joint {
    std::string name;
    std::int32_t parent{-1};
    Transform bindLocal{};
    Mat4 inverseBind{Mat4::identity()};
};
struct JointPose { Vec3 translation{}; Quat rotation{}; Vec3 scale{1,1,1}; };
struct AnimationKey { float time{}; JointPose pose{}; };
struct JointTrack { std::uint32_t joint{}; std::vector<AnimationKey> keys; };
struct AnimationClip {
    std::string name;
    float duration{};
    std::vector<JointTrack> tracks;
};
class Skeleton {
public:
    std::vector<Joint> joints;
    bool validHierarchy() const noexcept;
};
class Animator {
public:
    explicit Animator(const Skeleton* skeleton = nullptr) : skeleton_(skeleton) {}
    void setSkeleton(const Skeleton* skeleton) noexcept { skeleton_ = skeleton; }
    void play(const AnimationClip* clip, bool loop = true) noexcept;
    void update(float deltaSeconds);
    const std::vector<Mat4>& skinMatrices() const noexcept { return skinMatrices_; }
    float time() const noexcept { return time_; }
private:
    const Skeleton* skeleton_{};
    const AnimationClip* clip_{};
    std::vector<Mat4> skinMatrices_;
    float time_{};
    bool loop_{true};
};
}
