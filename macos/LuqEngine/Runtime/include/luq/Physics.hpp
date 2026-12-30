#pragma once
#include "Runtime.hpp"
#include <cstdint>
#include <vector>

namespace luq {
enum class ColliderType : std::uint8_t { Sphere, Plane, Box };
struct Collider {
    ColliderType type{ColliderType::Sphere};
    float radius{0.5f};
    Vec3 halfExtents{0.5f,0.5f,0.5f};
    Vec3 normal{0,1,0};
    float offset{};
    static Collider sphere(float radius);
    static Collider plane(Vec3 normal,float offset=0.0f);
    static Collider box(Vec3 halfExtents);
};
struct RigidBody {
    std::uint32_t id{};
    Transform transform{};
    Vec3 velocity{};
    Vec3 accumulatedForce{};
    Collider collider{};
    float mass{1.0f};
    float restitution{0.15f};
    float friction{0.6f};
    bool isStatic{};
};
class PhysicsWorld {
public:
    explicit PhysicsWorld(Vec3 gravity={0,-9.81f,0});
    std::uint32_t addBody(RigidBody body);
    bool removeBody(std::uint32_t id);
    RigidBody* body(std::uint32_t id) noexcept;
    const RigidBody* body(std::uint32_t id) const noexcept;
    void applyForce(std::uint32_t id,Vec3 force) noexcept;
    void step(float deltaSeconds,std::uint32_t substeps=4);
    const std::vector<RigidBody>& bodies() const noexcept;
    void setGravity(Vec3 gravity) noexcept;
private:
    Vec3 gravity_;
    std::vector<RigidBody> bodies_;
    std::uint32_t nextId_{1};
    void solvePlane(RigidBody& body,const Collider& plane);
    void solveSpherePair(RigidBody& a,RigidBody& b);
    void solveSphereBox(RigidBody& sphere,RigidBody& box);
    void solveBoxPair(RigidBody& a,RigidBody& b);
};
}
