#pragma once
#include "luq/ECS.hpp"
#include <vector>

namespace luq {
class Prefab {
public:
    explicit Prefab(nlohmann::json document);
    const nlohmann::json& document() const noexcept { return document_; }
    static Prefab capture(const Registry& registry,const std::vector<Entity>& entities);
    std::vector<Entity> instantiate(Registry& registry) const;
private:
    nlohmann::json document_;
};
}
