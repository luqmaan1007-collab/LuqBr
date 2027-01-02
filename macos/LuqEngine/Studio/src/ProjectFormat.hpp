#pragma once
#include <filesystem>
#include <fstream>
#include <nlohmann/json.hpp>
#include <stdexcept>
#include <string>

namespace lino::project_format {
inline bool supportedVersion(const nlohmann::json& value) {
    return value.is_object() && value.contains("version") && value["version"].is_number_integer() && value["version"].get<int>() == 1;
}

inline bool validProjectManifest(const nlohmann::json& value) {
    if (!value.is_object()) return false;
    if (value.contains("version") && !supportedVersion(value)) return false;
    if (value.contains("format")) {
        if (!value["format"].is_string()) return false;
        const auto format = value["format"].get<std::string>();
        if (format != "lino-project" && format != "lino") return false;
    }
    const bool hasMarker = (value.contains("format") && (value["format"] == "lino-project" || value["format"] == "lino"))
        || (value.contains("engine") && value["engine"] == "Lino")
        || (value.contains("package") && value["package"].is_object())
        || (value.contains("packageIdentifier") && value["packageIdentifier"].is_string());
    if (!hasMarker) return false;
    if (value.contains("name") && (!value["name"].is_string() || value["name"].get<std::string>().empty())) return false;
    if (value.contains("package")) {
        if (!value["package"].is_object()) return false;
        if (value["package"].contains("identifier") && (!value["package"]["identifier"].is_string() || value["package"]["identifier"].get<std::string>().empty())) return false;
    }
    return true;
}

inline bool validScene(const nlohmann::json& value) {
    if (!value.is_object()) return false;
    if (value.contains("version") && !supportedVersion(value)) return false;
    if (value.contains("format") && (!value["format"].is_string() || value["format"] != "luqscene")) return false;
    if (!value.contains("objects") || !value["objects"].is_array()) return false;
    for (const auto& object : value["objects"]) if (!object.is_object()) return false;
    return true;
}

inline void writeJsonAtomically(const std::filesystem::path& destination, const nlohmann::json& value) {
    std::filesystem::create_directories(destination.parent_path());
    auto temporary = destination;
    temporary += ".tmp";
    auto backup = destination;
    backup += ".bak";
    {
        std::ofstream output(temporary, std::ios::binary | std::ios::trunc);
        if (!output) throw std::runtime_error("Cannot create temporary file: " + temporary.string());
        const auto serialized = value.dump(2);
        output.write(serialized.data(), static_cast<std::streamsize>(serialized.size()));
        output.flush();
        if (!output) {
            output.close();
            std::error_code ignored;
            std::filesystem::remove(temporary, ignored);
            throw std::runtime_error("Cannot write temporary file: " + temporary.string());
        }
    }
    std::error_code error;
    const bool hadDestination = std::filesystem::exists(destination);
    if (hadDestination) {
        std::filesystem::remove(backup, error);
        error.clear();
        std::filesystem::rename(destination, backup, error);
        if (error) {
            std::filesystem::remove(temporary);
            throw std::runtime_error("Cannot protect existing file: " + error.message());
        }
    }
    std::filesystem::rename(temporary, destination, error);
    if (error) {
        if (hadDestination) {
            std::error_code restoreError;
            std::filesystem::rename(backup, destination, restoreError);
        }
        std::filesystem::remove(temporary);
        throw std::runtime_error("Cannot replace file: " + error.message());
    }
    if (hadDestination) std::filesystem::remove(backup, error);
}
}
