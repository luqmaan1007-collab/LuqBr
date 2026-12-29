#include "luq/Cloth.hpp"
#include <algorithm>
#include <cmath>
#include <cstdint>
#include <unordered_map>

namespace luq {
static Vec3 add(Vec3 a, Vec3 b){return {a.x+b.x,a.y+b.y,a.z+b.z};}
static Vec3 sub(Vec3 a, Vec3 b){return {a.x-b.x,a.y-b.y,a.z-b.z};}
static Vec3 mul(Vec3 a,float s){return {a.x*s,a.y*s,a.z*s};}
static float dot(Vec3 a,Vec3 b){return a.x*b.x+a.y*b.y+a.z*b.z;}
static float length(Vec3 a){return std::sqrt(dot(a,a));}
static Vec3 normalized(Vec3 a){float l=length(a);return l>1e-7f?mul(a,1.0f/l):Vec3{0,1,0};}
ClothCollider ClothCollider::sphere(Vec3 center,float r){return {ClothColliderType::Sphere,center,center,std::max(0.001f,r)};}
ClothCollider ClothCollider::capsule(Vec3 start,Vec3 end,float r){return {ClothColliderType::Capsule,start,end,std::max(0.001f,r)};}
Cloth::Cloth(ClothSettings s):settings_(s) {
    settings_.columns=std::max(2u,settings_.columns);
    settings_.rows=std::max(2u,settings_.rows);
    settings_.spacing=std::max(0.001f,settings_.spacing);
    settings_.particleRadius=std::clamp(settings_.particleRadius,0.001f,settings_.spacing*0.49f);
    for(std::uint32_t y=0;y<settings_.rows;++y) for(std::uint32_t x=0;x<settings_.columns;++x) {
        Vec3 p{float(x)*settings_.spacing,1.5f-float(y)*settings_.spacing,0};
        vertices_.push_back({p, {0,0,1}, {float(x)/float(settings_.columns-1),float(y)/float(settings_.rows-1)}});
        previous_.push_back(p);
    }
    auto link=[&](std::uint32_t a,std::uint32_t b,float rest,float k){constraints_.push_back({a,b,rest,k});};
    for(std::uint32_t y=0;y<settings_.rows;++y) for(std::uint32_t x=0;x<settings_.columns;++x) {
        auto i=y*settings_.columns+x;
        if(x+1<settings_.columns) link(i,i+1,settings_.spacing,settings_.stretchStiffness);
        if(y+1<settings_.rows) link(i,i+settings_.columns,settings_.spacing,settings_.stretchStiffness);
        if(x+2<settings_.columns) link(i,i+2,2*settings_.spacing,settings_.bendStiffness);
        if(y+2<settings_.rows) link(i,i+2*settings_.columns,2*settings_.spacing,settings_.bendStiffness);
        if(x+1<settings_.columns&&y+1<settings_.rows) link(i,i+settings_.columns+1,settings_.spacing*1.41421356f,settings_.stretchStiffness*0.7f);
    }
}
bool Cloth::pinned(std::uint32_t i) const noexcept {return settings_.pinTopEdge&&i/settings_.columns==0;}
void Cloth::setColliders(std::vector<ClothCollider> colliders){colliders_=std::move(colliders);}
void Cloth::step(float delta,std::uint32_t iterations) {
    const float dt=std::clamp(delta,1.0f/300.0f,1.0f/20.0f),dt2=dt*dt;
    for(std::uint32_t i=0;i<vertices_.size();++i) if(!pinned(i)) {
        auto p=vertices_[i].position;
        auto velocity=mul(sub(p,previous_[i]),1.0f-settings_.damping);
        previous_[i]=p;
        vertices_[i].position=add(add(p,velocity),{settings_.windStrength*0.18f*dt2,settings_.gravity*dt2,settings_.windStrength*0.08f*dt2});
    }
    for(std::uint32_t n=0;n<std::max(1u,iterations);++n){solveConstraints();solveCollisions();}
    updateNormals();
}
void Cloth::solveConstraints() {
    for(const auto& c:constraints_) {
        if(pinned(c.a)&&pinned(c.b)) continue;
        auto delta=sub(vertices_[c.b].position,vertices_[c.a].position);
        auto d=length(delta); if(d<1e-7f) continue;
        auto correction=mul(delta,((d-c.rest)/d)*c.stiffness);
        if(pinned(c.a)) vertices_[c.b].position=sub(vertices_[c.b].position,correction);
        else if(pinned(c.b)) vertices_[c.a].position=add(vertices_[c.a].position,correction);
        else {vertices_[c.a].position=add(vertices_[c.a].position,mul(correction,0.5f));vertices_[c.b].position=sub(vertices_[c.b].position,mul(correction,0.5f));}
    }
}
struct Cell {int x,y,z;bool operator==(const Cell& o)const noexcept{return x==o.x&&y==o.y&&z==o.z;}};
struct CellHash {std::size_t operator()(const Cell& c)const noexcept {auto h=std::uint64_t(std::uint32_t(c.x))*0x9e3779b185ebca87ULL;h^=std::uint64_t(std::uint32_t(c.y))*0xc2b2ae3d27d4eb4fULL;h^=std::uint64_t(std::uint32_t(c.z))*0x165667b19e3779f9ULL;return std::size_t(h^(h>>32));}};
void Cloth::solveCollisions() {
    const float particle=settings_.particleRadius;
    for(std::uint32_t i=0;i<vertices_.size();++i) {
        if(pinned(i)) continue;
        auto& p=vertices_[i].position;
        for(const auto& collider:colliders_) {
            Vec3 closest=collider.a;
            if(collider.type==ClothColliderType::Capsule) {
                auto ab=sub(collider.b,collider.a);float denom=dot(ab,ab);
                float t=denom>1e-8f?std::clamp(dot(sub(p,collider.a),ab)/denom,0.0f,1.0f):0.0f;
                closest=add(collider.a,mul(ab,t));
            }
            auto delta=sub(p,closest);float d=length(delta),minimum=collider.radius+particle;
            if(d<minimum){auto n=d>1e-7f?mul(delta,1.0f/d):Vec3{0,1,0};p=add(closest,mul(n,minimum));}
        }
    }
    if(!settings_.selfCollision) return;
    const float cellSize=std::max(particle*2.0f,settings_.spacing*0.5f);
    std::unordered_map<Cell,std::vector<std::uint32_t>,CellHash> grid;
    auto cellOf=[&](Vec3 p){return Cell{int(std::floor(p.x/cellSize)),int(std::floor(p.y/cellSize)),int(std::floor(p.z/cellSize))};};
    for(std::uint32_t i=0;i<vertices_.size();++i) grid[cellOf(vertices_[i].position)].push_back(i);
    const float minDistance=particle*2.0f;
    for(std::uint32_t i=0;i<vertices_.size();++i) {
        if(pinned(i)) continue;
        auto& p=vertices_[i].position;Cell c=cellOf(p);
        for(int z=-1;z<=1;++z) for(int y=-1;y<=1;++y) for(int x=-1;x<=1;++x) {
            auto it=grid.find({c.x+x,c.y+y,c.z+z});if(it==grid.end())continue;
            for(auto j:it->second) {
                if(j<=i)continue;
                int ix=int(i%settings_.columns),iy=int(i/settings_.columns);
                int jx=int(j%settings_.columns),jy=int(j/settings_.columns);
                if(std::abs(ix-jx)<=1&&std::abs(iy-jy)<=1)continue;
                if(pinned(j))continue;
                auto delta=sub(vertices_[j].position,p);float d=length(delta);
                if(d<minDistance&&d>1e-7f) {
                    auto correction=mul(delta,(minDistance-d)/d*0.5f);
                    p=sub(p,correction);vertices_[j].position=add(vertices_[j].position,correction);
                }
            }
        }
    }
}
void Cloth::updateNormals() {
    for(auto& v:vertices_) v.normal={0,0,0};
    for(std::uint32_t y=0;y+1<settings_.rows;++y) for(std::uint32_t x=0;x+1<settings_.columns;++x) {
        auto a=y*settings_.columns+x,b=a+1,c=a+settings_.columns;
        auto u=sub(vertices_[b].position,vertices_[a].position),v=sub(vertices_[c].position,vertices_[a].position);
        Vec3 n{u.y*v.z-u.z*v.y,u.z*v.x-u.x*v.z,u.x*v.y-u.y*v.x};
        for(auto i:{a,b,c}) vertices_[i].normal=add(vertices_[i].normal,n);
    }
    for(auto& v:vertices_){float l=length(v.normal);if(l>1e-7f)v.normal=mul(v.normal,1.0f/l);else v.normal={0,0,1};}
}
float Cloth::wrinkleEnergy() const noexcept {
    float e=0; for(const auto& c:constraints_) {float strain=(length(sub(vertices_[c.b].position,vertices_[c.a].position))-c.rest)/c.rest;e+=strain*strain;}
    return e/float(std::max<std::size_t>(1,constraints_.size()));
}
}
