#define MINIAUDIO_IMPLEMENTATION
#include "miniaudio.h"
#include "luq/Audio.hpp"
#include <algorithm>
#include <cmath>
#include <unordered_map>

namespace luq {
struct AudioEngine::Impl {
    ma_engine engine{};
    bool ready{};
    std::uint32_t nextId{1};
    std::unordered_map<std::uint32_t,ma_sound*> sounds;
    std::unordered_map<std::uint32_t,ma_uint64> pausedCursors;
};
AudioEngine::AudioEngine():impl_(std::make_unique<Impl>()){}
AudioEngine::~AudioEngine(){shutdown();}
AudioEngine::AudioEngine(AudioEngine&& other) noexcept:impl_(std::move(other.impl_)){}
AudioEngine& AudioEngine::operator=(AudioEngine&& other) noexcept { if(this!=&other){shutdown();impl_=std::move(other.impl_);}return *this; }
bool AudioEngine::initialize(){
    if(!impl_) impl_=std::make_unique<Impl>();
    if(impl_->ready) return true;
    ma_engine_config config=ma_engine_config_init();
    config.listenerCount=1;
    impl_->ready=ma_engine_init(&config,&impl_->engine)==MA_SUCCESS;
    return impl_->ready;
}
void AudioEngine::shutdown() noexcept {
    if(!impl_||!impl_->ready) return;
    for(auto& entry:impl_->sounds){ma_sound_stop(entry.second);ma_sound_uninit(entry.second);delete entry.second;}
    impl_->sounds.clear();
    impl_->pausedCursors.clear();
    ma_engine_uninit(&impl_->engine);
    impl_->ready=false;
}
bool AudioEngine::initialized() const noexcept{return impl_&&impl_->ready;}
AudioPlayback AudioEngine::play(const std::string& path,bool loop,bool stream,float volume){
    if(!initialized()||path.empty()) return {};
    auto* sound=new ma_sound{};
    ma_uint32 flags=stream?MA_SOUND_FLAG_STREAM:0;
    if(ma_sound_init_from_file(&impl_->engine,path.c_str(),flags,nullptr,nullptr,sound)!=MA_SUCCESS){delete sound;return {};}
    ma_sound_set_looping(sound,loop?MA_TRUE:MA_FALSE);
    ma_sound_set_volume(sound,std::clamp(volume,0.0f,4.0f));
    if(ma_sound_start(sound)!=MA_SUCCESS){ma_sound_uninit(sound);delete sound;return {};}
    std::uint32_t id=impl_->nextId++;
    if(id==0) id=impl_->nextId++;
    impl_->sounds.emplace(id,sound);
    return {id};
}
bool AudioEngine::stop(AudioPlayback playback) noexcept {
    if(!initialized()) return false;
    auto it=impl_->sounds.find(playback.id);if(it==impl_->sounds.end())return false;
    ma_sound_stop(it->second);ma_sound_uninit(it->second);delete it->second;impl_->sounds.erase(it);return true;
}
bool AudioEngine::pause(AudioPlayback playback) noexcept {
    if(!initialized())return false;auto it=impl_->sounds.find(playback.id);if(it==impl_->sounds.end())return false;
    ma_uint64 cursor=0;
    ma_sound_get_cursor_in_pcm_frames(it->second,&cursor);
    impl_->pausedCursors[playback.id]=cursor;
    return ma_sound_stop(it->second)==MA_SUCCESS;
}
bool AudioEngine::resume(AudioPlayback playback) noexcept {
    if(!initialized())return false;auto it=impl_->sounds.find(playback.id);if(it==impl_->sounds.end())return false;
    auto cursor=impl_->pausedCursors.find(playback.id);
    if(cursor!=impl_->pausedCursors.end()) { ma_sound_seek_to_pcm_frame(it->second,cursor->second); impl_->pausedCursors.erase(cursor); }
    return ma_sound_start(it->second)==MA_SUCCESS;
}
bool AudioEngine::setVolume(AudioPlayback playback,float volume) noexcept {
    if(!initialized())return false;auto it=impl_->sounds.find(playback.id);if(it==impl_->sounds.end())return false;
    ma_sound_set_volume(it->second,std::clamp(volume,0.0f,4.0f));return true;
}
bool AudioEngine::setPosition(AudioPlayback playback,Vec3 position) noexcept {
    if(!initialized())return false;auto it=impl_->sounds.find(playback.id);if(it==impl_->sounds.end())return false;
    ma_sound_set_position(it->second,position.x,position.y,position.z);return true;
}
void AudioEngine::setListener(const AudioListener& listener) noexcept {
    if(!initialized())return;
    ma_engine_listener_set_position(&impl_->engine,0,listener.position.x,listener.position.y,listener.position.z);
    ma_engine_listener_set_direction(&impl_->engine,0,listener.direction.x,listener.direction.y,listener.direction.z);
    ma_engine_listener_set_world_up(&impl_->engine,0,listener.worldUp.x,listener.worldUp.y,listener.worldUp.z);
}
void AudioEngine::setMasterVolume(float volume) noexcept {
    if(initialized())ma_engine_set_volume(&impl_->engine,std::clamp(volume,0.0f,4.0f));
}
}
