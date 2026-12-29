#pragma once
#include "Runtime.hpp"
#include <cstdint>
#include <vector>
namespace luq {
enum class ClothColliderType : std::uint8_t { Sphere, Capsule };
struct ClothCollider {
    ClothColliderType type{ClothColliderType::Sphere}; Vec3 a{}; Vec3 b{}; float radius{0.1f};
    static ClothCollider sphere(Vec3 center,float radius);
    static ClothCollider capsule(Vec3 start,Vec3 end,float radius);
};
struct ClothTriangle { Vec3 a{}; Vec3 b{}; Vec3 c{}; Vec3 normal{0,0,1}; };
struct ClothSettings {
    std::uint32_t columns{48},rows{48}; float spacing{0.025f}; float gravity{-9.81f}; float damping{0.015f};
    float stretchStiffness{0.92f}; float bendStiffness{0.18f}; float windStrength{0.8f}; float particleRadius{0.0125f};
    bool pinTopEdge{true}; bool selfCollision{true};
};
struct ClothVertex { Vec3 position; Vec3 normal; Vec2 uv; };
class Cloth {
public:
    explicit Cloth(ClothSettings settings={});
    void step(float deltaSeconds,std::uint32_t solverIterations=8);
    void setColliders(std::vector<ClothCollider> colliders);
    void setTriangleColliders(std::vector<ClothTriangle> triangles);
    const std::vector<ClothVertex>& vertices() const noexcept{return vertices_;}
    float wrinkleEnergy() const noexcept;
    const ClothSettings& settings() const noexcept{return settings_;}
private:
    struct Constraint{std::uint32_t a,b;float rest,stiffness;};
    ClothSettings settings_;std::vector<ClothVertex> vertices_;std::vector<Vec3> previous_;std::vector<Constraint> constraints_;
    std::vector<ClothCollider> colliders_;std::vector<ClothTriangle> triangles_;
    bool pinned(std::uint32_t index) const noexcept;void solveConstraints();void solveCollisions();void updateNormals();
};
}
