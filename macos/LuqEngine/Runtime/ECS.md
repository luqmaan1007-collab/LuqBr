# Lino Core ECS

The runtime ECS is implemented in `include/luq/ECS.hpp` and `src/ECS.cpp`.

## Entity identity and lifetime

Each entity exposes a persistent 64-bit `stableId` and a runtime handle containing a slot and generation. Destroying an entity invalidates the old handle, removes its components, detaches its children, and permits safe slot reuse with a new generation. A requested stable ID cannot be reused while it is alive.

## Components

Components are stored in type-specific pools. Register serializable component types once per registry:

```cpp
registry.registerComponent<Health>(
    "Health",
    [](const Health& value) { return nlohmann::json{{"value", value.value}}; },
    [](const nlohmann::json& value) { return Health{value.at("value").get<int>()}; }
);
```

`TransformComponent` is registered by default. Component registration is explicit: a scene containing an unregistered component is rejected instead of silently dropping data.

## Transforms

A transform stores local position, quaternion rotation, scale and a parent stable ID. `setParent` rejects stale entities and hierarchy cycles. `worldTransform` composes parent transforms and detects broken or cyclic hierarchies. Destroying a parent detaches its children while preserving their local transforms.

## Systems

`SystemScheduler` runs named callbacks in deterministic registration order subject to declared `after` dependencies. Unknown dependencies and cycles are errors. Delta time must be finite and non-negative.

## Scene archives and prefabs

`Registry::serialize` and `Registry::deserialize` use the independent `lino-ecs-scene` version 1 JSON archive. Loading validates the document, stable IDs, component registrations and transform graph before replacing the registry state. Prefabs capture selected entities and instantiate them with new stable IDs while remapping internal transform-parent references.

This ECS archive is currently a runtime API; the existing editor `luqscene` project files remain backward compatible and have not yet been migrated to ECS archives. That editor integration is a later phase.

## Playable demo

Build target `lino-ecs-showcase` is a small 3D raylib application demonstrating entity creation, component storage, hierarchical transforms and a scheduled movement/jump system. Controls: WASD or arrow keys to move, Space to jump, right mouse to orbit and mouse wheel to zoom.

## Verification

The `luq_ecs_tests` CTest target covers stable IDs, stale handles, component registration, hierarchy composition and cycle rejection, serialization round trips, prefab instantiation/remapping, and system dependency order/cycle detection.
