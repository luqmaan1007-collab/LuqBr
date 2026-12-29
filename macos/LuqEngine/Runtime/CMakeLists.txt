cmake_minimum_required(VERSION 3.24)
project(LuqRuntime VERSION 0.3.0 LANGUAGES CXX)

option(LUQ_BUILD_TESTS "Build runtime tests" ON)
option(LUQ_ENABLE_METAL "Compile Apple Metal shader sources into the app bundle" OFF)

add_library(luq_runtime STATIC
    src/Runtime.cpp
    src/Cloth.cpp
    src/Animation.cpp
    src/Backend.cpp
)
target_include_directories(luq_runtime PUBLIC include)
target_compile_features(luq_runtime PUBLIC cxx_std_20)
set_target_properties(luq_runtime PROPERTIES POSITION_INDEPENDENT_CODE ON)

if(ANDROID)
    target_compile_definitions(luq_runtime PUBLIC LUQ_PLATFORM_ANDROID=1)
elseif(APPLE)
    target_compile_definitions(luq_runtime PUBLIC LUQ_PLATFORM_APPLE=1)
elseif(WIN32)
    target_compile_definitions(luq_runtime PUBLIC LUQ_PLATFORM_WINDOWS=1)
endif()

if(LUQ_BUILD_TESTS)
    enable_testing()
    add_executable(luq_runtime_tests tests/runtime_tests.cpp)
    target_link_libraries(luq_runtime_tests PRIVATE luq_runtime)
    add_test(NAME luq_runtime_tests COMMAND luq_runtime_tests)
endif()

install(TARGETS luq_runtime ARCHIVE DESTINATION lib)
install(DIRECTORY include/ DESTINATION include)
