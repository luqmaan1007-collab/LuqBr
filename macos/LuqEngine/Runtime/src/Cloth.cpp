#include "luq/Cloth.hpp"
#include <algorithm>
#include <cmath>

namespace luq {
static Vec3 add(Vec3 a, Vec3 b){return {a.x+b.x,a.y+b.y,a.z+b.z};}
static Vec3 sub(Vec3 a, Vec3 b){return {a.x-b.x,a.y-b.y,a.z-b.z};}
static Vec3 mul(Vec3 a,float s){return {a.x*s,a.y*s,a.z*s};}
static float length(Vec3 a){return std::sqrt(a.x*a.x+a.y*a.y+a.z*a.z);}
Cloth::Cloth(ClothSettings s):settings_(s) {
    settings_.columns=std::max(2u,settings_.columns);
    settings_.rows=std::max(2u,settings_.rows);
    settings_.spacing=std::max(0.001f,settings_.spacing);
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
void Cloth::step(float delta,std::uint32_t iterations) {
    const float dt=std::clamp(delta,1.0f/300.0f,1.0f/20.0f),dt2=dt*dt;
    for(std::uint32_t i=0;i<vertices_.size();++i) if(!pinned(i)) {
        auto p=vertices_[i].position;
        auto velocity=mul(sub(p,previous_[i]),1.0f-settings_.damping);
        previous_[i]=p;
        vertices_[i].position=add(add(p,velocity),{settings_.windStrength*0.18f*dt2,settings_.gravity*dt2,settings_.windStrength*0.08f*dt2});
    }
    for(std::uint32_t n=0;n<std::max(1u,iterations);++n) solveConstraints();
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
