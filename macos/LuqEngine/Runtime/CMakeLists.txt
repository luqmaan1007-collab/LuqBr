cmake_minimum_required(VERSION 3.24)
project(LinoRuntime VERSION 1.1.0 LANGUAGES CXX)

option(LUQ_BUILD_TESTS "Build runtime tests" ON)
option(LUQ_BUILD_PLAYER "Build the playable Lino game player" ON)

include(FetchContent)
FetchContent_Declare(miniaudio URL https://github.com/mackron/miniaudio/archive/refs/tags/0.11.21.tar.gz)
FetchContent_MakeAvailable(miniaudio)

add_library(luq_runtime STATIC
    src/Runtime.cpp
    src/Cloth.cpp
    src/Animation.cpp
    src/Physics.cpp
    src/Audio.cpp
    src/Backend.cpp
)
target_include_directories(luq_runtime PUBLIC include PRIVATE ${miniaudio_SOURCE_DIR})
target_compile_features(luq_runtime PUBLIC cxx_std_20)
set_target_properties(luq_runtime PROPERTIES POSITION_INDEPENDENT_CODE ON)

if(APPLE)
    enable_language(OBJCXX)
    target_sources(luq_runtime PRIVATE src/MetalBackend.mm)
    target_link_libraries(luq_runtime PUBLIC "-framework Foundation" "-framework Metal" "-framework AudioToolbox" "-framework CoreAudio" "-framework CoreFoundation")
    set_source_files_properties(src/MetalBackend.mm PROPERTIES COMPILE_FLAGS "-fobjc-arc")
endif()

if(WIN32)
    target_link_libraries(luq_runtime PUBLIC winmm ole32 avrt uuid)
endif()

if(ANDROID)
    target_link_libraries(luq_runtime PUBLIC OpenSLES aaudio log android)
endif()

if(LUQ_BUILD_PLAYER AND NOT ANDROID)
    set(BUILD_EXAMPLES OFF CACHE BOOL "" FORCE)
    set(BUILD_GAMES OFF CACHE BOOL "" FORCE)
    set(BUILD_TESTING OFF CACHE BOOL "" FORCE)
    FetchContent_Declare(raylib GIT_REPOSITORY https://github.com/raysan5/raylib.git GIT_TAG 5.5)
    FetchContent_Declare(nlohmann_json URL https://github.com/nlohmann/json/releases/download/v3.11.3/json.tar.xz)
    FetchContent_MakeAvailable(raylib nlohmann_json)
    add_executable(lino-player src/LinoPlayer.cpp)
    target_link_libraries(lino-player PRIVATE luq_runtime raylib nlohmann_json::nlohmann_json)
    target_compile_features(lino-player PRIVATE cxx_std_20)
    set_target_properties(lino-player PROPERTIES OUTPUT_NAME "Lino")
endif()

if(LUQ_BUILD_TESTS)
    enable_testing()
    add_executable(luq_runtime_tests tests/runtime_tests.cpp)
    target_link_libraries(luq_runtime_tests PRIVATE luq_runtime)
    add_test(NAME luq_runtime_tests COMMAND luq_runtime_tests)
endif()

install(TARGETS luq_runtime ARCHIVE DESTINATION lib)
install(DIRECTORY include/ DESTINATION include)
