#include "sdl_bridge.h"
#include <SDL3/SDL.h>

struct NxDisplay {
    SDL_Window *window;
    SDL_Renderer *renderer;
};

NxDisplay *nx_open(const char *title, int width, int height)
{
    if (!SDL_Init(SDL_INIT_VIDEO)) {
        return NULL;
    }
    NxDisplay *display = SDL_calloc(1, sizeof(*display));
    if (!display) {
        SDL_OutOfMemory();
        SDL_Quit();
        return NULL;
    }
    if (!SDL_CreateWindowAndRenderer(title, width, height, 0,
                                     &display->window, &display->renderer) ||
        !SDL_SetRenderLogicalPresentation(display->renderer, width, height,
                                          SDL_LOGICAL_PRESENTATION_LETTERBOX) ||
        !SDL_SetRenderDrawBlendMode(display->renderer, SDL_BLENDMODE_BLEND)) {
        char message[512];
        SDL_strlcpy(message, SDL_GetError(), sizeof(message));
        nx_close(display);
        SDL_SetError("%s", message);
        return NULL;
    }
    return display;
}

void nx_close(NxDisplay *display)
{
    if (display->renderer) SDL_DestroyRenderer(display->renderer);
    if (display->window) SDL_DestroyWindow(display->window);
    SDL_free(display);
    SDL_Quit();
}

const char *nx_error(void)
{
    return SDL_GetError();
}

bool nx_poll_close(NxDisplay *display)
{
    SDL_Event event;
    for (int i = 0; i < 256 && SDL_PollEvent(&event); ++i) {
        if (event.type == SDL_EVENT_QUIT ||
            (event.type == SDL_EVENT_WINDOW_CLOSE_REQUESTED &&
             event.window.windowID == SDL_GetWindowID(display->window))) {
            return true;
        }
    }
    return false;
}

bool nx_key_down(NxDisplay *display, const char *name)
{
    if (SDL_GetKeyboardFocus() != display->window) return false;
    SDL_Scancode key = SDL_GetScancodeFromName(name);
    if (key == SDL_SCANCODE_UNKNOWN) return false;
    int count = 0;
    const bool *keys = SDL_GetKeyboardState(&count);
    return (int)key < count && keys[key];
}

bool nx_color(NxDisplay *display, int r, int g, int b, int a)
{
    return SDL_SetRenderDrawColor(display->renderer, (Uint8)r, (Uint8)g,
                                  (Uint8)b, (Uint8)a);
}

bool nx_clear(NxDisplay *display)
{
    return SDL_RenderClear(display->renderer);
}

bool nx_fill(NxDisplay *display, float x, float y, float w, float h)
{
    SDL_FRect rect = {x, y, w, h};
    return SDL_RenderFillRect(display->renderer, &rect);
}

bool nx_present(NxDisplay *display)
{
    return SDL_RenderPresent(display->renderer);
}
