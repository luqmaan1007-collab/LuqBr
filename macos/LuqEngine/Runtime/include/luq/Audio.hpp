#pragma once
#include "Runtime.hpp"
#include <cstdint>
#include <memory>
#include <string>

namespace luq {
struct AudioListener {
    Vec3 position{};
    Vec3 direction{0,0,-1};
    Vec3 worldUp{0,1,0};
};
struct AudioPlayback {
    std::uint32_t id{};
    explicit operator bool() const noexcept { return id!=0; }
};
class AudioEngine {
public:
    AudioEngine();
    ~AudioEngine();
    AudioEngine(AudioEngine&&) noexcept;
    AudioEngine& operator=(AudioEngine&&) noexcept;
    AudioEngine(const AudioEngine&)=delete;
    AudioEngine& operator=(const AudioEngine&)=delete;
    bool initialize();
    void shutdown() noexcept;
    bool initialized() const noexcept;
    AudioPlayback play(const std::string& path,bool loop=false,bool stream=false,float volume=1.0f);
    bool stop(AudioPlayback playback) noexcept;
    bool pause(AudioPlayback playback) noexcept;
    bool resume(AudioPlayback playback) noexcept;
    bool setVolume(AudioPlayback playback,float volume) noexcept;
    bool setPosition(AudioPlayback playback,Vec3 position) noexcept;
    void setListener(const AudioListener& listener) noexcept;
    void setMasterVolume(float volume) noexcept;
private:
    struct Impl;
    std::unique_ptr<Impl> impl_;
};
}
