#include "../src/ProjectFormat.hpp"
#include <cassert>
#include <filesystem>
#include <fstream>
#include <string>

int main() {
    using nlohmann::json;
    const json manifest = {{"format","lino-project"},{"version",1},{"name","Test"},{"engine","Lino"}};
    const json scene = {{"format","luqscene"},{"version",1},{"name","Main"},{"objects",json::array({{{"id","cube"},{"name","Cube"}}})}};
    assert(lino::project_format::validProjectManifest(manifest));
    assert(lino::project_format::validProjectManifest({{"engine","Lino"},{"name","Legacy"}}));
    assert(!lino::project_format::validProjectManifest({{"format","lino-project"},{"version",2}}));
    assert(!lino::project_format::validProjectManifest({{"format","lino-project"},{"version","1"}}));
    assert(!lino::project_format::validProjectManifest({{"format","other"},{"version",1}}));
    assert(lino::project_format::validScene(scene));
    assert(lino::project_format::validScene({{"objects",json::array()}}));
    assert(!lino::project_format::validScene({{"format","luqscene"},{"version",2},{"objects",json::array()}}));
    assert(!lino::project_format::validScene({{"format","luqscene"},{"version",1},{"objects",json::array({1})}}));
    const auto root = std::filesystem::temp_directory_path() / "lino-project-format-tests";
    std::filesystem::remove_all(root);
    std::filesystem::create_directories(root);
    const auto path = root / "Scenes" / "Main.luqscene";
    lino::project_format::writeJsonAtomically(path, scene);
    {
        std::ifstream input(path);
        json loaded;
        input >> loaded;
        assert(lino::project_format::validScene(loaded));
    }
    const json replacement = {{"format","luqscene"},{"version",1},{"name","Replacement"},{"objects",json::array()}};
    lino::project_format::writeJsonAtomically(path, replacement);
    {
        std::ifstream input(path);
        json loaded;
        input >> loaded;
        assert(loaded["name"] == "Replacement");
    }
    for (const auto& entry : std::filesystem::directory_iterator(path.parent_path())) assert(entry.path().extension() != ".tmp" && entry.path().extension() != ".bak");
    std::filesystem::remove_all(root);
    return 0;
}
