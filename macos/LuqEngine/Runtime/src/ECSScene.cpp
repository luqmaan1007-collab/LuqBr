#include "luq/ECSScene.hpp"
#include <algorithm>
#include <unordered_map>

namespace luq {
Prefab::Prefab(nlohmann::json document):document_(std::move(document)) {
    if(!document_.is_object()||document_.value("format",std::string{})!="lino-ecs-scene"||document_.value("version",0)!=1||!document_.contains("entities")||!document_["entities"].is_array())
        throw std::invalid_argument("Prefab must contain a version 1 Lino ECS scene document");
}
Prefab Prefab::capture(const Registry& registry,const std::vector<Entity>& entities) {
    nlohmann::json document={{"format","lino-ecs-scene"},{"version",1},{"entities",nlohmann::json::array()}};
    const auto full=registry.serialize();
    for(const auto entity:entities) {
        if(!registry.alive(entity)) throw std::invalid_argument("Cannot capture a stale prefab entity");
        auto it=std::find_if(full["entities"].begin(),full["entities"].end(),[&](const nlohmann::json& item){return item["id"]==entity.stableId;});
        if(it!=full["entities"].end()) document["entities"].push_back(*it);
    }
    return Prefab(std::move(document));
}
std::vector<Entity> Prefab::instantiate(Registry& registry) const {
    const auto registered=registry.registeredComponents();
    for(const auto& item:document_["entities"]) for(auto it=item.at("components").begin();it!=item.at("components").end();++it)
        if(std::find(registered.begin(),registered.end(),it.key())==registered.end())
            throw std::runtime_error("Prefab component is not registered: "+it.key());
    std::unordered_map<std::uint64_t,std::uint64_t> remap;
    for(const auto& item:document_["entities"]) {
        const auto oldId=item.at("id").get<std::uint64_t>();
        if(oldId==0||remap.contains(oldId)) throw std::runtime_error("Prefab contains duplicate or zero entity IDs");
        remap.emplace(oldId,registry.create().stableId);
    }
    nlohmann::json combined=registry.serialize();
    for(const auto& item:document_["entities"]) {
        const auto oldId=item.at("id").get<std::uint64_t>();
        auto components=item.at("components");
        if(components.contains("Transform")) {
            auto& transform=components["Transform"];
            const auto parent=transform.value("parent",std::uint64_t{0});
            if(auto it=remap.find(parent);it!=remap.end()) transform["parent"]=it->second;
            else if(parent!=0) transform["parent"]=0;
        }
        const auto newId=remap.at(oldId);
        auto target=std::find_if(combined["entities"].begin(),combined["entities"].end(),[&](const nlohmann::json& entry){return entry["id"]==newId;});
        if(target==combined["entities"].end()) throw std::runtime_error("Prefab instance entity was not allocated");
        (*target)["components"]=std::move(components);
    }
    try {
        registry.deserialize(combined);
    } catch(...) {
        for(const auto& [sourceId,instanceId]:remap) {
            (void)sourceId;
            const auto allocated=registry.find(instanceId);
            if(allocated) registry.destroy(allocated);
        }
        throw;
    }
    std::vector<Entity> result;
    result.reserve(remap.size());
    for(const auto& item:document_["entities"]) result.push_back(registry.find(remap.at(item.at("id").get<std::uint64_t>())));
    return result;
}
}
