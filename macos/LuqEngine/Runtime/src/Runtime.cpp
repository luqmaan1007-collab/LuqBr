#include "luq/Runtime.hpp"
namespace luq {
Mat4 Mat4::identity() {
    Mat4 m{};
    m.v[0]=m.v[5]=m.v[10]=m.v[15]=1.0f;
    return m;
}
}
