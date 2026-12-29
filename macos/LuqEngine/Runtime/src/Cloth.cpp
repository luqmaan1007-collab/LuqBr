#include "luq/Cloth.hpp"
#include <algorithm>
#include <cmath>
#include <cstdint>
#include <unordered_map>
namespace luq {
static Vec3 add(Vec3 a,Vec3 b){return {a.x+b.x,a.y+b.y,a.z+b.z};}
static Vec3 sub(Vec3 a,Vec3 b){return {a.x-b.x,a.y-b.y,a.z-b.z};}
static Vec3 mul(Vec3 a,float s){return {a.x*s,a.y*s,a.z*s};}
static float dot(Vec3 a,Vec3 b){return a.x*b.x+a.y*b.y+a.z*b.z;}
static float length(Vec3 a){return std::sqrt(dot(a,a));}
static Vec3 normalized(Vec3 a){float l=length(a);return l>1e-7f?mul(a,1.0f/l):Vec3{0,1,0};}
ClothCollider ClothCollider::sphere(Vec3 c,float r){return {ClothColliderType::Sphere,c,c,std::max(0.001f,r)};}
ClothCollider ClothCollider::capsule(Vec3 a,Vec3 b,float r){return {ClothColliderType::Capsule,a,b,std::max(0.001f,r)};}
Cloth::Cloth(ClothSettings s):settings_(s){
 settings_.columns=std::max(2u,s.columns);settings_.rows=std::max(2u,s.rows);settings_.spacing=std::max(0.001f,s.spacing);settings_.particleRadius=std::clamp(s.particleRadius,0.001f,settings_.spacing*0.49f);
 for(std::uint32_t y=0;y<settings_.rows;++y)for(std::uint32_t x=0;x<settings_.columns;++x){Vec3 p{float(x)*settings_.spacing,1.5f-float(y)*settings_.spacing,0};vertices_.push_back({p,{0,0,1},{float(x)/float(settings_.columns-1),float(y)/float(settings_.rows-1)}});previous_.push_back(p);}
 auto link=[&](std::uint32_t a,std::uint32_t b,float r,float k){constraints_.push_back({a,b,r,k});};
 for(std::uint32_t y=0;y<settings_.rows;++y)for(std::uint32_t x=0;x<settings_.columns;++x){auto i=y*settings_.columns+x;if(x+1<settings_.columns)link(i,i+1,settings_.spacing,settings_.stretchStiffness);if(y+1<settings_.rows)link(i,i+settings_.columns,settings_.spacing,settings_.stretchStiffness);if(x+2<settings_.columns)link(i,i+2,2*settings_.spacing,settings_.bendStiffness);if(y+2<settings_.rows)link(i,i+2*settings_.columns,2*settings_.spacing,settings_.bendStiffness);if(x+1<settings_.columns&&y+1<settings_.rows)link(i,i+settings_.columns+1,settings_.spacing*1.41421356f,settings_.stretchStiffness*0.7f);}
}
bool Cloth::pinned(std::uint32_t i)const noexcept{return settings_.pinTopEdge&&i/settings_.columns==0;}
void Cloth::setColliders(std::vector<ClothCollider> c){colliders_=std::move(c);}
void Cloth::setTriangleColliders(std::vector<ClothTriangle> t){triangles_=std::move(t);}
void Cloth::step(float delta,std::uint32_t iterations){
 float dt=std::clamp(delta,1.0f/300.0f,1.0f/20.0f),dt2=dt*dt;
 for(std::uint32_t i=0;i<vertices_.size();++i)if(!pinned(i)){auto p=vertices_[i].position;auto v=mul(sub(p,previous_[i]),1.0f-settings_.damping);previous_[i]=p;vertices_[i].position=add(add(p,v),{settings_.windStrength*0.18f*dt2,settings_.gravity*dt2,settings_.windStrength*0.08f*dt2});}
 for(std::uint32_t n=0;n<std::max(1u,iterations);++n){solveConstraints();solveCollisions();}updateNormals();
}
void Cloth::solveConstraints(){for(const auto& c:constraints_){if(pinned(c.a)&&pinned(c.b))continue;auto dlt=sub(vertices_[c.b].position,vertices_[c.a].position);float d=length(dlt);if(d<1e-7f)continue;auto fix=mul(dlt,((d-c.rest)/d)*c.stiffness);if(pinned(c.a))vertices_[c.b].position=sub(vertices_[c.b].position,fix);else if(pinned(c.b))vertices_[c.a].position=add(vertices_[c.a].position,fix);else{vertices_[c.a].position=add(vertices_[c.a].position,mul(fix,0.5f));vertices_[c.b].position=sub(vertices_[c.b].position,mul(fix,0.5f));}}}
struct Cell{int x,y,z;bool operator==(const Cell& o)const noexcept{return x==o.x&&y==o.y&&z==o.z;}};
struct CellHash{std::size_t operator()(const Cell& c)const noexcept{auto h=std::uint64_t(std::uint32_t(c.x))*0x9e3779b185ebca87ULL;h^=std::uint64_t(std::uint32_t(c.y))*0xc2b2ae3d27d4eb4fULL;h^=std::uint64_t(std::uint32_t(c.z))*0x165667b19e3779f9ULL;return std::size_t(h^(h>>32));}};
static Vec3 closestTriangle(Vec3 p,Vec3 a,Vec3 b,Vec3 c){
 Vec3 ab=sub(b,a),ac=sub(c,a),ap=sub(p,a);float d1=dot(ab,ap),d2=dot(ac,ap);if(d1<=0&&d2<=0)return a;
 Vec3 bp=sub(p,b);float d3=dot(ab,bp),d4=dot(ac,bp);if(d3>=0&&d4<=d3)return b;
 float vc=d1*d4-d3*d2;if(vc<=0&&d1>=0&&d3<=0)return add(a,mul(ab,d1/(d1-d3)));
 Vec3 cp=sub(p,c);float d5=dot(ab,cp),d6=dot(ac,cp);if(d6>=0&&d5<=d6)return c;
 float vb=d5*d2-d1*d6;if(vb<=0&&d2>=0&&d6<=0)return add(a,mul(ac,d2/(d2-d6)));
 float va=d3*d6-d5*d4;if(va<=0&&(d4-d3)>=0&&(d5-d6)>=0)return add(b,mul(sub(c,b),(d4-d3)/((d4-d3)+(d5-d6))));
 float inv=1.0f/std::max(1e-8f,va+vb+vc),v=vb*inv,w=vc*inv;return add(a,add(mul(ab,v),mul(ac,w)));
}
void Cloth::solveCollisions(){
 float radius=settings_.particleRadius;
 for(std::uint32_t i=0;i<vertices_.size();++i){if(pinned(i))continue;auto& p=vertices_[i].position;
  for(const auto& c:colliders_){Vec3 q=c.a;if(c.type==ClothColliderType::Capsule){auto ab=sub(c.b,c.a);float den=dot(ab,ab),t=den>1e-8f?std::clamp(dot(sub(p,c.a),ab)/den,0.0f,1.0f):0.0f;q=add(c.a,mul(ab,t));}auto dlt=sub(p,q);float d=length(dlt),minimum=c.radius+radius;if(d<minimum)p=add(q,mul(d>1e-7f?mul(dlt,1.0f/d):Vec3{0,1,0},minimum));}
  for(const auto& tri:triangles_){auto q=closestTriangle(p,tri.a,tri.b,tri.c),n=normalized(tri.normal);float sd=dot(sub(p,q),n);if(std::abs(sd)<radius)p=add(q,mul(n,(sd>=0?1.0f:-1.0f)*radius));}
 }
 if(!settings_.selfCollision)return;
 float cellSize=std::max(radius*2.0f,settings_.spacing*0.5f);std::unordered_map<Cell,std::vector<std::uint32_t>,CellHash> grid;
 auto cellOf=[&](Vec3 p){return Cell{int(std::floor(p.x/cellSize)),int(std::floor(p.y/cellSize)),int(std::floor(p.z/cellSize))};};
 for(std::uint32_t i=0;i<vertices_.size();++i)grid[cellOf(vertices_[i].position)].push_back(i);
 float minD=radius*2.0f;
 for(std::uint32_t i=0;i<vertices_.size();++i){if(pinned(i))continue;auto& p=vertices_[i].position;Cell c=cellOf(p);
  for(int z=-1;z<=1;++z)for(int y=-1;y<=1;++y)for(int x=-1;x<=1;++x){auto it=grid.find({c.x+x,c.y+y,c.z+z});if(it==grid.end())continue;for(auto j:it->second){if(j<=i)continue;int ix=int(i%settings_.columns),iy=int(i/settings_.columns),jx=int(j%settings_.columns),jy=int(j/settings_.columns);if(std::abs(ix-jx)<=1&&std::abs(iy-jy)<=1)continue;if(pinned(j))continue;auto dlt=sub(vertices_[j].position,p);float d=length(dlt);if(d<minD&&d>1e-7f){auto fix=mul(dlt,(minD-d)/d*0.5f);p=sub(p,fix);vertices_[j].position=add(vertices_[j].position,fix);}}}
 }
}
void Cloth::updateNormals(){for(auto& v:vertices_)v.normal={0,0,0};for(std::uint32_t y=0;y+1<settings_.rows;++y)for(std::uint32_t x=0;x+1<settings_.columns;++x){auto a=y*settings_.columns+x,b=a+1,c=a+settings_.columns;auto u=sub(vertices_[b].position,vertices_[a].position),v=sub(vertices_[c].position,vertices_[a].position);Vec3 n{u.y*v.z-u.z*v.y,u.z*v.x-u.x*v.z,u.x*v.y-u.y*v.x};for(auto i:{a,b,c})vertices_[i].normal=add(vertices_[i].normal,n);}for(auto& v:vertices_){float l=length(v.normal);v.normal=l>1e-7f?mul(v.normal,1.0f/l):Vec3{0,0,1};}}
float Cloth::wrinkleEnergy()const noexcept{float e=0;for(const auto& c:constraints_){float s=(length(sub(vertices_[c.b].position,vertices_[c.a].position))-c.rest)/c.rest;e+=s*s;}return e/float(std::max<std::size_t>(1,constraints_.size()));}
}
