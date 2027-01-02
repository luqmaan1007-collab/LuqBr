#include "luq/ECS.hpp"
#include <algorithm>
#include <cmath>
#include <functional>
#include <exception>

namespace luq {
namespace {
Quat multiply(Quat a,Quat b) {
    return {a.w*b.x+a.x*b.w+a.y*b.z-a.z*b.y,
            a.w*b.y-a.x*b.z+a.y*b.w+a.z*b.x,
            a.w*b.z+a.x*b.y-a.y*b.x+a.z*b.w,
            a.w*b.w-a.x*b.x-a.y*b.y-a.z*b.z};
}
Vec3 rotate(Quat q,Vec3 v) {
    const Quat p{v.x,v.y,v.z,0};
    const Quat inverse{-q.x,-q.y,-q.z,q.w};
    const Quat r=multiply(multiply(q,p),inverse);
    return {r.x,r.y,r.z};
}
Vec3 multiply(Vec3 a,Vec3 b) { return {a.x*b.x,a.y*b.y,a.z*b.z}; }
Transform combine(const Transform& parent,const Transform& local) {
    const Vec3 offset=rotate(parent.rotation,multiply(parent.scale,local.position));
    Transform result;
    result.position={parent.position.x+offset.x,parent.position.y+offset.y,parent.position.z+offset.z};
    result.rotation=multiply(parent.rotation,local.rotation);
    result.scale=multiply(parent.scale,local.scale);
    return result;
}
nlohmann::json vec3(Vec3 v) { return nlohmann::json::array({v.x,v.y,v.z}); }
Vec3 readVec3(const nlohmann::json& value) {
    if(!value.is_array()||value.size()!=3) throw std::runtime_error("Expected a three-value vector");
    for(const auto& item:value) if(!item.is_number()||!std::isfinite(item.get<float>())) throw std::runtime_error("Vector values must be finite numbers");
    return {value[0].get<float>(),value[1].get<float>(),value[2].get<float>()};
}
nlohmann::json encodeTransform(const TransformComponent& value) {
    return {{"position",vec3(value.local.position)},
            {"rotation",{value.local.rotation.x,value.local.rotation.y,value.local.rotation.z,value.local.rotation.w}},
            {"scale",vec3(value.local.scale)},{"parent",value.parent}};
}
TransformComponent decodeTransform(const nlohmann::json& value) {
    if(!value.is_object()) throw std::runtime_error("Transform component must be an object");
    TransformComponent result;
    result.local.position=readVec3(value.at("position"));
    result.local.scale=readVec3(value.at("scale"));
    const auto& q=value.at("rotation");
    if(!q.is_array()||q.size()!=4) throw std::runtime_error("Rotation must contain four quaternion values");
    for(const auto& item:q) if(!item.is_number()||!std::isfinite(item.get<float>())) throw std::runtime_error("Quaternion values must be finite numbers");
    result.local.rotation={q[0].get<float>(),q[1].get<float>(),q[2].get<float>(),q[3].get<float>()};
    result.parent=value.value("parent",std::uint64_t{0});
    return result;
}
}
Registry::Registry() {
    registerComponent<TransformComponent>("Transform",encodeTransform,decodeTransform);
}
Entity Registry::create(std::uint64_t stableId) {
    if(stableId==0) {
        while(nextId_==0||idToSlot_.contains(nextId_)) ++nextId_;
        stableId=nextId_++;
    } else {
        if(idToSlot_.contains(stableId)) throw std::logic_error("Stable entity ID already exists");
        if(stableId==UINT64_MAX) throw std::overflow_error("Stable entity ID space exhausted");
        nextId_=std::max(nextId_,stableId+1);
    }
    std::uint32_t index;
    if(freeSlots_.empty()) { index=static_cast<std::uint32_t>(slots_.size()); slots_.push_back({}); }
    else { index=freeSlots_.back(); freeSlots_.pop_back(); }
    auto& slot=slots_[index];
    slot.stableId=stableId;
    slot.alive=true;
    idToSlot_[stableId]=index;
    return {index,slot.generation,stableId};
}
bool Registry::destroy(Entity entity) {
    if(!alive(entity)) return false;
    for(const auto other:entities()) if(other!=entity) {
        if(auto* transform=get<TransformComponent>(other);transform&&transform->parent==entity.stableId) transform->parent=0;
    }
    for(auto& [type,pool]:storage_) { (void)type; pool->erase(entity.stableId); }
    auto& slot=slots_[entity.slot];
    idToSlot_.erase(entity.stableId);
    slot.alive=false;
    slot.stableId=0;
    ++slot.generation;
    if(slot.generation==0) ++slot.generation;
    freeSlots_.push_back(entity.slot);
    return true;
}
bool Registry::alive(Entity entity) const noexcept {
    return entity.slot<slots_.size()&&slots_[entity.slot].alive&&slots_[entity.slot].generation==entity.generation&&slots_[entity.slot].stableId==entity.stableId;
}
Entity Registry::find(std::uint64_t stableId) const noexcept {
    auto it=idToSlot_.find(stableId);
    if(it==idToSlot_.end()) return {};
    const auto& slot=slots_[it->second];
    return {it->second,slot.generation,stableId};
}
std::vector<Entity> Registry::entities() const {
    std::vector<Entity> result;
    result.reserve(idToSlot_.size());
    for(std::uint32_t i=0;i<slots_.size();++i) if(slots_[i].alive) result.push_back({i,slots_[i].generation,slots_[i].stableId});
    std::sort(result.begin(),result.end(),[](Entity a,Entity b){return a.stableId<b.stableId;});
    return result;
}
void Registry::clear() {
    for(auto& [type,pool]:storage_) { (void)type; pool->clear(); }
    slots_.clear(); freeSlots_.clear(); idToSlot_.clear(); nextId_=1;
}
bool Registry::setParent(Entity child,Entity parent) {
    if(!alive(child)||!alive(parent)||child==parent) return false;
    auto* transform=get<TransformComponent>(child);
    if(!transform) transform=&emplace<TransformComponent>(child);
    std::uint64_t cursor=parent.stableId;
    std::unordered_set<std::uint64_t> visited;
    while(cursor!=0) {
        if(cursor==child.stableId||!visited.insert(cursor).second) return false;
        const auto ancestor=find(cursor);
        if(!ancestor) return false;
        const auto* ancestorTransform=get<TransformComponent>(ancestor);
        cursor=ancestorTransform?ancestorTransform->parent:0;
    }
    transform->parent=parent.stableId;
    return true;
}
bool Registry::clearParent(Entity child) {
    if(!alive(child)) return false;
    auto* transform=get<TransformComponent>(child);
    if(!transform) return false;
    transform->parent=0;
    return true;
}
Transform Registry::worldTransform(Entity entity) const {
    if(!alive(entity)) throw std::invalid_argument("Cannot resolve a stale entity transform");
    std::unordered_set<std::uint64_t> visited;
    std::function<Transform(Entity)> resolve=[&](Entity current)->Transform {
        if(!visited.insert(current.stableId).second) throw std::runtime_error("Transform hierarchy contains a cycle");
        const auto* local=get<TransformComponent>(current);
        if(!local) return Transform{};
        if(local->parent==0) return local->local;
        const auto parent=find(local->parent);
        if(!parent) throw std::runtime_error("Transform hierarchy references a missing parent");
        return combine(resolve(parent),local->local);
    };
    return resolve(entity);
}
nlohmann::json Registry::serialize() const {
    nlohmann::json document={{"format","lino-ecs-scene"},{"version",1},{"entities",nlohmann::json::array()}};
    for(const auto entity:entities()) {
        nlohmann::json components=nlohmann::json::object();
        for(const auto& [name,descriptor]:descriptors_) {
            auto value=descriptor.encode(entity.stableId);
            if(!value.is_null()) components[name]=std::move(value);
        }
        document["entities"].push_back({{"id",entity.stableId},{"components",std::move(components)}});
    }
    return document;
}
void Registry::deserialize(const nlohmann::json& document) {
    if(!document.is_object()||document.value("format",std::string{})!="lino-ecs-scene"||document.value("version",0)!=1||!document.contains("entities")||!document["entities"].is_array())
        throw std::runtime_error("Unsupported or malformed Lino ECS scene");
    std::unordered_set<std::uint64_t> ids;
    for(const auto& item:document["entities"]) {
        if(!item.is_object()||!item.contains("id")||!item["id"].is_number_unsigned()||!item.contains("components")||!item["components"].is_object())
            throw std::runtime_error("Malformed ECS entity record");
        const auto id=item["id"].get<std::uint64_t>();
        if(id==0||id==UINT64_MAX||!ids.insert(id).second) throw std::runtime_error("Duplicate, zero or exhausted stable entity ID");
        for(auto it=item["components"].begin();it!=item["components"].end();++it)
            if(!descriptors_.contains(it.key())) throw std::runtime_error("Unregistered component in scene: "+it.key());
    }
    const auto previous=serialize();
    auto apply=[&](const nlohmann::json& source) {
        clear();
        for(const auto& item:source["entities"]) create(item["id"].get<std::uint64_t>());
        for(const auto& item:source["entities"]) {
            const auto id=item["id"].get<std::uint64_t>();
            for(auto it=item["components"].begin();it!=item["components"].end();++it) descriptors_.at(it.key()).decode(id,it.value());
        }
        for(const auto entity:entities()) {
            const auto* transform=get<TransformComponent>(entity);
            if(transform&&transform->parent!=0&&!find(transform->parent)) throw std::runtime_error("Scene transform parent does not exist");
            (void)worldTransform(entity);
        }
    };
    try {
        apply(document);
    } catch(...) {
        try { apply(previous); } catch(...) { std::terminate(); }
        throw;
    }
}
std::vector<std::string> Registry::registeredComponents() const {
    std::vector<std::string> result;
    result.reserve(descriptors_.size());
    for(const auto& [name,descriptor]:descriptors_) { (void)descriptor; result.push_back(name); }
    std::sort(result.begin(),result.end());
    return result;
}
void SystemScheduler::add(std::string name,System system,std::vector<std::string> after) {
    if(name.empty()||!system) throw std::invalid_argument("Systems require a name and callback");
    if(std::any_of(entries_.begin(),entries_.end(),[&](const Entry& entry){return entry.name==name;})) throw std::logic_error("System name already registered");
    entries_.push_back({std::move(name),std::move(system),std::move(after)});
}
std::vector<std::size_t> SystemScheduler::order() const {
    std::vector<std::size_t> result;
    std::unordered_map<std::string,std::size_t> indices;
    for(std::size_t i=0;i<entries_.size();++i) indices.emplace(entries_[i].name,i);
    std::vector<unsigned> indegree(entries_.size());
    std::vector<std::vector<std::size_t>> edges(entries_.size());
    for(std::size_t i=0;i<entries_.size();++i) for(const auto& dependency:entries_[i].after) {
        auto it=indices.find(dependency);
        if(it==indices.end()) throw std::logic_error("Unknown system dependency: "+dependency);
        edges[it->second].push_back(i);
        ++indegree[i];
    }
    std::vector<bool> emitted(entries_.size());
    while(result.size()<entries_.size()) {
        std::size_t next=entries_.size();
        for(std::size_t i=0;i<entries_.size();++i) if(!emitted[i]&&indegree[i]==0) { next=i; break; }
        if(next==entries_.size()) throw std::logic_error("System dependency cycle detected");
        emitted[next]=true; result.push_back(next);
        for(auto target:edges[next]) --indegree[target];
    }
    return result;
}
void SystemScheduler::run(Registry& registry,float deltaTime) {
    if(!std::isfinite(deltaTime)||deltaTime<0) throw std::invalid_argument("System delta time must be finite and non-negative");
    for(auto index:order()) entries_[index].callback(registry,deltaTime);
}
std::vector<std::string> SystemScheduler::executionOrder() const {
    std::vector<std::string> result;
    for(auto index:order()) result.push_back(entries_[index].name);
    return result;
}
}
