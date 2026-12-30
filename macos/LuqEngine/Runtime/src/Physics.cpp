#include "luq/Physics.hpp"
#include <algorithm>
#include <cmath>

namespace luq {
static Vec3 add(Vec3 a,Vec3 b){return {a.x+b.x,a.y+b.y,a.z+b.z};}
static Vec3 sub(Vec3 a,Vec3 b){return {a.x-b.x,a.y-b.y,a.z-b.z};}
static Vec3 mul(Vec3 a,float s){return {a.x*s,a.y*s,a.z*s};}
static float dot(Vec3 a,Vec3 b){return a.x*b.x+a.y*b.y+a.z*b.z;}
static float length(Vec3 a){return std::sqrt(dot(a,a));}
static Vec3 normalized(Vec3 a){float n=length(a);return n>1.0e-6f?mul(a,1.0f/n):Vec3{0,1,0};}
Collider Collider::sphere(float value){Collider c;c.type=ColliderType::Sphere;c.radius=std::max(0.001f,value);return c;}
Collider Collider::plane(Vec3 value,float distance){Collider c;c.type=ColliderType::Plane;c.normal=normalized(value);c.offset=distance;return c;}
PhysicsWorld::PhysicsWorld(Vec3 gravity):gravity_(gravity){}
std::uint32_t PhysicsWorld::addBody(RigidBody value){value.id=nextId_++;if(value.mass<=0)value.mass=1.0f;if(value.collider.type==ColliderType::Plane)value.isStatic=true;bodies_.push_back(value);return value.id;}
bool PhysicsWorld::removeBody(std::uint32_t id){auto it=std::find_if(bodies_.begin(),bodies_.end(),[&](const RigidBody& b){return b.id==id;});if(it==bodies_.end())return false;bodies_.erase(it);return true;}
RigidBody* PhysicsWorld::body(std::uint32_t id) noexcept{auto it=std::find_if(bodies_.begin(),bodies_.end(),[&](const RigidBody& b){return b.id==id;});return it==bodies_.end()?nullptr:&*it;}
const RigidBody* PhysicsWorld::body(std::uint32_t id) const noexcept{auto it=std::find_if(bodies_.begin(),bodies_.end(),[&](const RigidBody& b){return b.id==id;});return it==bodies_.end()?nullptr:&*it;}
void PhysicsWorld::applyForce(std::uint32_t id,Vec3 force) noexcept{if(auto* b=body(id);b&&!b->isStatic)b->accumulatedForce=add(b->accumulatedForce,force);}
void PhysicsWorld::setGravity(Vec3 gravity) noexcept{gravity_=gravity;}
const std::vector<RigidBody>& PhysicsWorld::bodies() const noexcept{return bodies_;}
void PhysicsWorld::solvePlane(RigidBody& b,const Collider& plane){
    Vec3 n=normalized(plane.normal);float distance=dot(b.transform.position,n)-plane.offset;
    float extent=b.collider.type==ColliderType::Sphere?b.collider.radius:0.0f;
    float penetration=extent-distance;if(penetration<=0)return;
    b.transform.position=add(b.transform.position,mul(n,penetration));
    float vn=dot(b.velocity,n);
    if(vn<0){b.velocity=sub(b.velocity,mul(n,(1.0f+b.restitution)*vn));Vec3 normalVelocity=mul(n,dot(b.velocity,n));Vec3 tangent=sub(b.velocity,normalVelocity);b.velocity=sub(b.velocity,mul(tangent,std::clamp(b.friction,0.0f,1.0f)));}
}
void PhysicsWorld::solveSpherePair(RigidBody& a,RigidBody& b){
    if(a.collider.type!=ColliderType::Sphere||b.collider.type!=ColliderType::Sphere)return;
    Vec3 delta=sub(b.transform.position,a.transform.position);float distance=length(delta);float target=a.collider.radius+b.collider.radius;
    if(distance>=target)return;
    Vec3 n=distance>1.0e-6f?mul(delta,1.0f/distance):Vec3{1,0,0};float invA=a.isStatic?0.0f:1.0f/a.mass;float invB=b.isStatic?0.0f:1.0f/b.mass;float total=invA+invB;if(total<=0)return;
    float penetration=target-distance+0.0001f;
    a.transform.position=sub(a.transform.position,mul(n,penetration*invA/total));
    b.transform.position=add(b.transform.position,mul(n,penetration*invB/total));
    Vec3 relative=sub(b.velocity,a.velocity);float closing=dot(relative,n);
    if(closing<0){float e=std::min(a.restitution,b.restitution);float impulse=-(1.0f+e)*closing/total;Vec3 j=mul(n,impulse);if(!a.isStatic)a.velocity=sub(a.velocity,mul(j,invA));if(!b.isStatic)b.velocity=add(b.velocity,mul(j,invB));}
}
void PhysicsWorld::step(float deltaSeconds,std::uint32_t substeps){
    if(!std::isfinite(deltaSeconds)||deltaSeconds<=0||bodies_.empty())return;
    substeps=std::clamp(substeps,1u,32u);float dt=std::min(deltaSeconds,0.25f)/static_cast<float>(substeps);
    for(std::uint32_t stepIndex=0;stepIndex<substeps;stepIndex++){
        for(auto& b:bodies_)if(!b.isStatic){float inverseMass=1.0f/std::max(b.mass,0.0001f);Vec3 acceleration=add(gravity_,mul(b.accumulatedForce,inverseMass));b.velocity=add(b.velocity,mul(acceleration,dt));b.transform.position=add(b.transform.position,mul(b.velocity,dt));}
        for(std::size_t i=0;i<bodies_.size();i++)for(std::size_t j=i+1;j<bodies_.size();j++)solveSpherePair(bodies_[i],bodies_[j]);
        for(auto& b:bodies_)if(!b.isStatic)for(const auto& plane:bodies_)if(plane.collider.type==ColliderType::Plane&&plane.id!=b.id)solvePlane(b,plane.collider);
    }
    for(auto& b:bodies_)b.accumulatedForce={};
}
}
