#include <SDL3/SDL.h>

bool neomink_audio_init(void)
{
    return SDL_InitSubSystem(SDL_INIT_AUDIO);
}

void neomink_audio_quit(void)
{
    SDL_QuitSubSystem(SDL_INIT_AUDIO);
}

void *neomink_audio_play(int channels, int frequency, const void *samples, int length, float gain)
{
    const SDL_AudioSpec source = {.format = SDL_AUDIO_S16LE, .channels = channels, .freq = frequency};
    SDL_AudioStream *stream =
        SDL_OpenAudioDeviceStream(SDL_AUDIO_DEVICE_DEFAULT_PLAYBACK, &source, NULL, NULL);
    if (!stream) return NULL;
    if (!SDL_SetAudioStreamGain(stream, gain) ||
        !SDL_PutAudioStreamData(stream, samples, length) ||
        !SDL_FlushAudioStream(stream) ||
        !SDL_ResumeAudioStreamDevice(stream)) {
        char error[512];
        SDL_strlcpy(error, SDL_GetError(), sizeof(error));
        SDL_DestroyAudioStream(stream);
        SDL_SetError("%s", error);
        return NULL;
    }
    return stream;
}

bool neomink_audio_playing(void *stream)
{
    return SDL_GetAudioStreamQueued(stream) > 0 || SDL_GetAudioStreamAvailable(stream) > 0;
}

bool neomink_audio_gain(void *stream, float gain)
{
    return SDL_SetAudioStreamGain(stream, gain);
}

void neomink_audio_stop(void *stream)
{
    SDL_DestroyAudioStream(stream);
}

bool neomink_audio_set_paused(void *stream, bool paused)
{
    return paused ? SDL_PauseAudioStreamDevice(stream) : SDL_ResumeAudioStreamDevice(stream);
}

bool neomink_audio_paused(void *stream)
{
    return SDL_AudioStreamDevicePaused(stream);
}
