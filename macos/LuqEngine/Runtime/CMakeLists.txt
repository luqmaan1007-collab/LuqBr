cmake_minimum_required(VERSION 3.24)
project(LuqRuntime VERSION 0.4.0 LANGUAGES CXX)

option(LUQ_BUILD_TESTS "Build runtime tests" ON)
option(LUQ_ENABLE_VULKAN "Build the Vulkan compute backend when the SDK is installed" ON)
option(LUQ_ENABLE_D3D12 "Build the Direct3D 12 compute backend on Windows" ON)

add_library(luq_runtime STATIC
    src/Runtime.cpp
    src/Cloth.cpp
    src/Animation.cpp
    src/Backend.cpp
)
target_include_directories(luq_runtime PUBLIC include)
target_compile_features(luq_runtime PUBLIC cxx_std_20)
set_target_properties(luq_runtime PROPERTIES POSITION_INDEPENDENT_CODE ON)

if(APPLE)
    enable_language(OBJCXX)
    target_sources(luq_runtime PRIVATE src/MetalBackend.mm)
    target_link_libraries(luq_runtime PUBLIC "-framework Foundation" "-framework Metal")
    set_source_files_properties(src/MetalBackend.mm PROPERTIES COMPILE_FLAGS "-fobjc-arc")
    target_compile_definitions(luq_runtime PUBLIC LUQ_HAS_METAL=1)
elseif(WIN32 AND LUQ_ENABLE_D3D12)
    target_sources(luq_runtime PRIVATE src/D3D12Backend.cpp)
    target_link_libraries(luq_runtime PUBLIC d3d12 dxgi d3dcompiler)
    target_compile_definitions(luq_runtime PUBLIC LUQ_HAS_D3D12=1)
endif()

if(LUQ_ENABLE_VULKAN)
    find_package(Vulkan QUIET)
    if(Vulkan_FOUND)
        find_program(LUQ_GLSLC glslc)
        if(LUQ_GLSLC)
            set(LUQ_VULKAN_SPV "${CMAKE_CURRENT_BINARY_DIR}/cloth_integrate.spv")
            add_custom_command(OUTPUT "${LUQ_VULKAN_SPV}"
                COMMAND "${LUQ_GLSLC}" "${CMAKE_CURRENT_SOURCE_DIR}/shaders/vulkan/cloth_integrate.comp" -o "${LUQ_VULKAN_SPV}"
                DEPENDS shaders/vulkan/cloth_integrate.comp
                VERBATIM)
            add_custom_target(luq_vulkan_shaders DEPENDS "${LUQ_VULKAN_SPV}")
            target_sources(luq_runtime PRIVATE src/VulkanBackend.cpp)
            add_dependencies(luq_runtime luq_vulkan_shaders)
            target_link_libraries(luq_runtime PUBLIC Vulkan::Vulkan)
            target_compile_definitions(luq_runtime PUBLIC LUQ_HAS_VULKAN=1 LUQ_VULKAN_CLOTH_SPV="${LUQ_VULKAN_SPV}")
        endif()
    endif()
endif()

if(LUQ_BUILD_TESTS)
    enable_testing()
    add_executable(luq_runtime_tests tests/runtime_tests.cpp)
    target_link_libraries(luq_runtime_tests PRIVATE luq_runtime)
    add_test(NAME luq_runtime_tests COMMAND luq_runtime_tests)
endif()

install(TARGETS luq_runtime ARCHIVE DESTINATION lib)
install(DIRECTORY include/ DESTINATION include)
