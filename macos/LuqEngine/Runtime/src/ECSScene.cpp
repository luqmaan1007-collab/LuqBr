#include "luq/ECSScene.hpp"
#include <unordered_map>

namespace luq {
Prefab::Prefab(nlohmann::json document):document_(std::move(document)) {
    if(!document_.is_object()||document_.value("format",std::string{})!="lino-ecs-scene"||document_.value("version",0)!=1||!document_.contains("entities")||!document_["entities"].is_array())
        throw std::invalid_argument("Prefab must contain a version 1 Lino ECS scene document");
}
Prefab Prefab::capture(const Registry& registry,const std::vector<Entity>& entities) {
    nlohmann::json document={{"format","lino-ecs-scene"},{"version",1},{"entities",nlohmann::json::array()}};
    for(const auto entity:entities) {
        if(!registry.alive(entity)) throw std::invalid_argument("Cannot capture a stale prefab entity");
        const auto full=registry.serialize();
        auto it=std::find_if(full["entities"].begin(),full["entities"].end(),[&](const nlohmann::json& item){return item["id"]==entity.stableId;});
        if(it!=full["entities"].end()) document["entities"].push_back(*it);
    }
    return Prefab(std::move(document));
}
std::vector<Entity> Prefab::instantiate(Registry& registry) const {
    std::unordered_map<std::uint64_t,std::uint64_t> remap;
    std::vector<Entity> result;
    result.reserve(document_["entities"].size());
    for(const auto& item:document_["entities"]) {
        const auto oldId=item.at("id").get<std::uint64_t>();
        const auto entity=registry.create();
        remap.emplace(oldId,entity.stableId);
        result.push_back(entity);
    }
    for(std::size_t i=0;i<result.size();++i) {
        auto components=document_["entities"][i].at("components");
        if(components.contains("Transform")) {
            auto& transform=components["Transform"];
            const auto parent=transform.value("parent",std::uint64_t{0});
            if(auto it=remap.find(parent);it!=remap.end()) transform["parent"]=it->second;
            else if(parent!=0) transform["parent"]=0;
        }
        for(auto it=components.begin();it!=components.end();++it) {
            const auto& registered=registry.registeredComponents();
            if(std::find(registered.begin(),registered.end(),it.key())==registered.end())
                throw std::runtime_error("Prefab component is not registered: "+it.key());
        }
        nlohmann::json single={{"format","lino-ecs-scene"},{"version",1},{"entities",nlohmann::json::array({{{"id",result[i].stableId},{"components",std::move(components)}}})}};
        const auto before=registry.serialize();
        nlohmann::json combined=before;
        for(auto& entry:single["entities"]) combined["entities"].push_back(std::move(entry));
        registry.deserialize(combined);
    }
    result.clear();
    for(const auto& item:document_["entities"]) result.push_back(registry.find(remap.at(item.at("id").get<std::uint64_t>())));
    return result;
}
}
