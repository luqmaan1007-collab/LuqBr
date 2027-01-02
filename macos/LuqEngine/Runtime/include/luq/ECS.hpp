#pragma once
#include "luq/Runtime.hpp"
#include <cstdint>
#include <functional>
#include <memory>
#include <stdexcept>
#include <string>
#include <typeindex>
#include <unordered_map>
#include <unordered_set>
#include <utility>
#include <vector>
#include <nlohmann/json.hpp>

namespace luq {
struct Entity {
    std::uint32_t slot{};
    std::uint32_t generation{};
    std::uint64_t stableId{};
    explicit operator bool() const noexcept { return stableId != 0; }
    friend bool operator==(const Entity&, const Entity&) = default;
};

struct TransformComponent {
    Transform local{};
    std::uint64_t parent{};
};

class Registry {
    struct Slot { std::uint32_t generation{1}; std::uint64_t stableId{}; bool alive{}; };
    struct IStorage { virtual ~IStorage()=default; virtual void erase(std::uint64_t)=0; virtual void clear()=0; };
    template<class T> struct Storage final : IStorage {
        std::unordered_map<std::uint64_t,T> values;
        void erase(std::uint64_t id) override { values.erase(id); }
        void clear() override { values.clear(); }
    };
    struct Descriptor {
        std::type_index type{typeid(void)};
        std::function<nlohmann::json(std::uint64_t)> encode;
        std::function<void(std::uint64_t,const nlohmann::json&)> decode;
    };
    std::vector<Slot> slots_;
    std::vector<std::uint32_t> freeSlots_;
    std::unordered_map<std::uint64_t,std::uint32_t> idToSlot_;
    std::unordered_map<std::type_index,std::unique_ptr<IStorage>> storage_;
    std::unordered_map<std::string,Descriptor> descriptors_;
    std::unordered_map<std::type_index,std::string> typeNames_;
    std::uint64_t nextId_{1};
    template<class T> Storage<T>& storage() {
        const auto key=std::type_index(typeid(T));
        auto it=storage_.find(key);
        if(it==storage_.end()) it=storage_.emplace(key,std::make_unique<Storage<T>>()).first;
        return *static_cast<Storage<T>*>(it->second.get());
    }
    template<class T> const Storage<T>* findStorage() const {
        auto it=storage_.find(std::type_index(typeid(T)));
        return it==storage_.end()?nullptr:static_cast<const Storage<T>*>(it->second.get());
    }
public:
    Registry();
    Entity create(std::uint64_t stableId=0);
    bool destroy(Entity entity);
    bool alive(Entity entity) const noexcept;
    Entity find(std::uint64_t stableId) const noexcept;
    std::vector<Entity> entities() const;
    std::size_t size() const noexcept { return idToSlot_.size(); }
    void clear();
    template<class T,class... Args> T& emplace(Entity entity,Args&&... args) {
        if(!alive(entity)) throw std::invalid_argument("Cannot add a component to a stale entity");
        auto& values=storage<T>().values;
        auto [it,inserted]=values.try_emplace(entity.stableId,std::forward<Args>(args)...);
        if(!inserted) throw std::logic_error("Entity already has this component");
        return it->second;
    }
    template<class T,class... Args> T& emplaceOrReplace(Entity entity,Args&&... args) {
        if(!alive(entity)) throw std::invalid_argument("Cannot add a component to a stale entity");
        return storage<T>().values.insert_or_assign(entity.stableId,T(std::forward<Args>(args)...)).first->second;
    }
    template<class T> T* get(Entity entity) {
        if(!alive(entity)) return nullptr;
        auto it=storage<T>().values.find(entity.stableId);
        return it==storage<T>().values.end()?nullptr:&it->second;
    }
    template<class T> const T* get(Entity entity) const {
        if(!alive(entity)) return nullptr;
        const auto* pool=findStorage<T>();
        if(!pool) return nullptr;
        auto it=pool->values.find(entity.stableId);
        return it==pool->values.end()?nullptr:&it->second;
    }
    template<class T> bool remove(Entity entity) {
        if(!alive(entity)) return false;
        auto it=storage_.find(std::type_index(typeid(T)));
        if(it==storage_.end()) return false;
        return static_cast<Storage<T>*>(it->second.get())->values.erase(entity.stableId)>0;
    }
    template<class T> bool has(Entity entity) const { return get<T>(entity)!=nullptr; }
    template<class T,class Encode,class Decode> void registerComponent(std::string name,Encode encode,Decode decode) {
        if(name.empty()) throw std::invalid_argument("Component name cannot be empty");
        const auto type=std::type_index(typeid(T));
        if(descriptors_.contains(name)||typeNames_.contains(type)) throw std::logic_error("Component type or name is already registered");
        Descriptor descriptor;
        descriptor.type=type;
        descriptor.encode=[this,encode](std::uint64_t id)->nlohmann::json {
            const auto entity=find(id);
            const auto* component=get<T>(entity);
            return component?encode(*component):nlohmann::json();
        };
        descriptor.decode=[this,decode](std::uint64_t id,const nlohmann::json& value) {
            const auto entity=find(id);
            if(!entity) throw std::runtime_error("Scene references an unknown entity");
            emplaceOrReplace<T>(entity,decode(value));
        };
        descriptors_.emplace(name,std::move(descriptor));
        typeNames_.emplace(type,std::move(name));
    }
    nlohmann::json serialize() const;
    void deserialize(const nlohmann::json& document);
    bool setParent(Entity child,Entity parent);
    bool clearParent(Entity child);
    Transform worldTransform(Entity entity) const;
    std::vector<std::string> registeredComponents() const;
};

class SystemScheduler {
public:
    using System=std::function<void(Registry&,float)>;
    void add(std::string name,System system,std::vector<std::string> after={});
    void run(Registry& registry,float deltaTime);
    std::vector<std::string> executionOrder() const;
private:
    struct Entry { std::string name; System callback; std::vector<std::string> after; };
    std::vector<Entry> entries_;
    std::vector<std::size_t> order() const;
};
}
