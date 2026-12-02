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

bool nx_notice(const char *message, bool error)
{
    return SDL_ShowSimpleMessageBox(
        error ? SDL_MESSAGEBOX_ERROR : SDL_MESSAGEBOX_INFORMATION,
        "Nexum", message, NULL);
}

int nx_confirm(const char *message)
{
    const SDL_MessageBoxButtonData buttons[] = {
        {SDL_MESSAGEBOX_BUTTON_ESCAPEKEY_DEFAULT | SDL_MESSAGEBOX_BUTTON_RETURNKEY_DEFAULT,
         0, "Cancelar"},
        {0, 1, "Ejecutar"}
    };
    const SDL_MessageBoxData details = {
        .flags = SDL_MESSAGEBOX_WARNING,
        .title = "Nexum",
        .message = message,
        .numbuttons = SDL_arraysize(buttons),
        .buttons = buttons
    };
    int choice = 0;
    if (!SDL_ShowMessageBox(&details, &choice)) return -1;
    return choice == 1;
}

static bool is_close(const NxDisplay *display, const SDL_Event *event)
{
    return event->type == SDL_EVENT_QUIT ||
           (event->type == SDL_EVENT_WINDOW_CLOSE_REQUESTED &&
            event->window.windowID == SDL_GetWindowID(display->window));
}

static bool draw_home(NxDisplay *display)
{
    SDL_Renderer *renderer = display->renderer;
    const SDL_FRect area = {48.0f, 112.0f, 544.0f, 176.0f};
    return SDL_SetRenderScale(renderer, 1.0f, 1.0f) &&
           nx_color(display, 17, 25, 37, 255) && nx_clear(display) &&
           nx_color(display, 81, 209, 184, 255) &&
           SDL_RenderRect(renderer, &area) &&
           SDL_SetRenderScale(renderer, 3.0f, 3.0f) &&
           SDL_RenderDebugText(renderer, 16.0f, 16.0f, "Nexum") &&
           SDL_SetRenderScale(renderer, 2.0f, 2.0f) &&
           nx_color(display, 233, 241, 247, 255) &&
           SDL_RenderDebugText(renderer, 48.0f, 82.0f, "No hay archivos abiertos") &&
           SDL_RenderDebugText(renderer, 33.0f, 105.0f, "Arrastra una carpeta o un .nexum") &&
           nx_present(display);
}

int nx_home(char **path)
{
    *path = NULL;
    NxDisplay *display = nx_open("Nexum", 640, 360);
    if (!display) return -1;
    SDL_SetEventEnabled(SDL_EVENT_DROP_FILE, true);
    int result = -1;
    SDL_Event event;
    if (draw_home(display)) {
        while (SDL_WaitEvent(&event)) {
            if (is_close(display, &event) ||
                (event.type == SDL_EVENT_KEY_DOWN && event.key.scancode == SDL_SCANCODE_ESCAPE)) {
                result = 0;
                break;
            }
            if (event.type == SDL_EVENT_DROP_FILE &&
                event.drop.windowID == SDL_GetWindowID(display->window) &&
                event.drop.data && event.drop.data[0]) {
                *path = SDL_strdup(event.drop.data);
                if (*path) result = 1;
                else SDL_OutOfMemory();
                break;
            }
            if (event.type == SDL_EVENT_WINDOW_EXPOSED && !draw_home(display)) break;
        }
    }
    char error[512];
    SDL_strlcpy(error, SDL_GetError(), sizeof(error));
    nx_close(display);
    if (result < 0) SDL_SetError("%s", error);
    return result;
}

void nx_free_path(char *path)
{
    SDL_free(path);
}

bool nx_poll_close(NxDisplay *display)
{
    SDL_Event event;
    for (int i = 0; i < 256 && SDL_PollEvent(&event); ++i) {
        if (is_close(display, &event)) {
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
