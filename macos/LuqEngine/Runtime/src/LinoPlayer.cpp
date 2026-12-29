#include "luq/Runtime.hpp"
#include <filesystem>
#include <iostream>
#include <string>

int main(int argc, char** argv) {
    const std::filesystem::path project = argc > 1 ? argv[1] : "project.lino";
    if (!std::filesystem::is_regular_file(project)) {
        std::cerr << "Lino project manifest not found: " << project.string() << '\n';
        return 2;
    }
    std::cout << "Lino Runtime " << LUQ_RUNTIME_VERSION << '\n';
    std::cout << "Project package: " << std::filesystem::absolute(project).string() << '\n';
    std::cout << "Runtime initialized. The game-specific scene and gameplay runtime must be linked by the project target.\n";
    return 0;
}
