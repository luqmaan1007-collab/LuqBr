#include "luq/Cloth.hpp"
#include "luq/Animation.hpp"
#include <cassert>
int main() {
    luq::Cloth cloth({12,12,0.04f});
    auto before=cloth.vertices().front().position;
    for(int i=0;i<30;++i) cloth.step(1.0f/60.0f);
    assert(cloth.vertices().size()==144);
    assert(cloth.vertices().front().position.y==before.y);
    assert(cloth.wrinkleEnergy()>=0.0f);
    luq::Skeleton skeleton;
    skeleton.joints.push_back({"root",-1,{},luq::Mat4::identity()});
    assert(skeleton.validHierarchy());
    return 0;
}
