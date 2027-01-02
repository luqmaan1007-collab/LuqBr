#include "luq/ECS.hpp"
#include "luq/ECSScene.hpp"
#include <cassert>
#include <cmath>
#include <stdexcept>
#include <string>
#include <vector>

struct Health { int value{100}; };
struct Velocity { float x{}; float y{}; float z{}; };

int main() {
    luq::Registry registry;
    registry.registerComponent<Health>("Health",[](const Health& value){return nlohmann::json{{"value",value.value}};},[](const nlohmann::json& value){return Health{value.at("value").get<int>()};});
    registry.registerComponent<Velocity>("Velocity",[](const Velocity& value){return nlohmann::json{{"x",value.x},{"y",value.y},{"z",value.z}};},[](const nlohmann::json& value){return Velocity{value.at("x").get<float>(),value.at("y").get<float>(),value.at("z").get<float>()};});
    auto parent=registry.create(1001);
    auto child=registry.create(1002);
    registry.emplace<Health>(parent,Health{75});
    registry.emplace<luq::TransformComponent>(parent,luq::TransformComponent{});
    registry.emplace<luq::TransformComponent>(child,luq::TransformComponent{});
    registry.get<luq::TransformComponent>(parent)->local.position={10,0,0};
    registry.get<luq::TransformComponent>(child)->local.position={0,2,0};
    assert(registry.setParent(child,parent));
    assert(!registry.setParent(parent,child));
    auto world=registry.worldTransform(child);
    assert(std::abs(world.position.x-10)<0.0001f);
    assert(std::abs(world.position.y-2)<0.0001f);
    assert(registry.find(1001)==parent);
    assert(registry.size()==2);
    auto document=registry.serialize();
    luq::Registry restored;
    restored.registerComponent<Health>("Health",[](const Health& value){return nlohmann::json{{"value",value.value}};},[](const nlohmann::json& value){return Health{value.at("value").get<int>()};});
    restored.registerComponent<Velocity>("Velocity",[](const Velocity& value){return nlohmann::json{{"x",value.x},{"y",value.y},{"z",value.z}};},[](const nlohmann::json& value){return Velocity{value.at("x").get<float>(),value.at("y").get<float>(),value.at("z").get<float>()};});
    restored.deserialize(document);
    assert(restored.size()==2);
    assert(restored.get<Health>(restored.find(1001))->value==75);
    assert(restored.get<luq::TransformComponent>(restored.find(1002))->parent==1001);
    assert(std::abs(restored.worldTransform(restored.find(1002)).position.y-2)<0.0001f);
    auto prefab=luq::Prefab::capture(restored,{restored.find(1001),restored.find(1002)});
    auto instances=prefab.instantiate(restored);
    assert(instances.size()==2);
    assert(instances[0].stableId!=1001);
    assert(restored.get<luq::TransformComponent>(instances[1])->parent==instances[0].stableId);
    assert(restored.size()==4);
    auto invalidPrefabDocument=prefab.document();
    invalidPrefabDocument["entities"][0]["components"]["Health"]["value"]="invalid";
    luq::Prefab invalidPrefab(std::move(invalidPrefabDocument));
    const auto countBeforeInvalidPrefab=restored.size();
    bool invalidPrefabRejected=false;
    try { (void)invalidPrefab.instantiate(restored); } catch(const std::exception&) { invalidPrefabRejected=true; }
    assert(invalidPrefabRejected);
    assert(restored.size()==countBeforeInvalidPrefab);
    auto stale=child;
    assert(registry.destroy(child));
    assert(!registry.alive(stale));
    auto replacement=registry.create();
    assert(replacement.slot==stale.slot);
    assert(replacement.generation!=stale.generation);
    assert(!registry.get<Health>(stale));
    bool duplicateRejected=false;
    try { registry.create(1001); } catch(const std::logic_error&) { duplicateRejected=true; }
    assert(duplicateRejected);
    const auto preservedCount=restored.size();
    bool malformedComponentRejected=false;
    auto malformedComponent=restored.serialize();
    malformedComponent["entities"][0]["components"]["Health"]["value"]="not-an-integer";
    try { restored.deserialize(malformedComponent); } catch(const std::exception&) { malformedComponentRejected=true; }
    assert(malformedComponentRejected);
    assert(restored.size()==preservedCount);
    assert(restored.get<Health>(restored.find(1001))->value==75);
    bool malformedRejected=false;
    try { restored.deserialize({{"format","lino-ecs-scene"},{"version",99},{"entities",nlohmann::json::array()}}); } catch(const std::runtime_error&) { malformedRejected=true; }
    assert(malformedRejected);
    luq::SystemScheduler scheduler;
    std::vector<std::string> order;
    scheduler.add("physics",[&](luq::Registry&,float dt){assert(dt>0);order.push_back("physics");},{"movement"});
    scheduler.add("movement",[&](luq::Registry&,float){order.push_back("movement");});
    scheduler.add("render",[&](luq::Registry&,float){order.push_back("render");},{"physics"});
    scheduler.run(registry,1.0f/60.0f);
    assert((order==std::vector<std::string>{"movement","physics","render"}));
    bool cycleRejected=false;
    luq::SystemScheduler cyclic;
    cyclic.add("a",[](luq::Registry&,float){},{"b"});
    cyclic.add("b",[](luq::Registry&,float){},{"a"});
    try { cyclic.run(registry,0.01f); } catch(const std::logic_error&) { cycleRejected=true; }
    assert(cycleRejected);
    return 0;
}
