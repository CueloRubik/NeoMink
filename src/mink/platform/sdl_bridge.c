#include "sdl_bridge.h"
#include <SDL3/SDL.h>

struct MinkDisplay {
    SDL_Window *window;
    SDL_Renderer *renderer;
};

MinkDisplay *mink_open(const char *title, int width, int height)
{
    if (!SDL_Init(SDL_INIT_VIDEO)) {
        return NULL;
    }
    MinkDisplay *display = SDL_calloc(1, sizeof(*display));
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
        mink_close(display);
        SDL_SetError("%s", message);
        return NULL;
    }
    return display;
}

void mink_close(MinkDisplay *display)
{
    if (display->renderer) SDL_DestroyRenderer(display->renderer);
    if (display->window) SDL_DestroyWindow(display->window);
    SDL_free(display);
    SDL_Quit();
}

const char *mink_error(void)
{
    return SDL_GetError();
}

bool mink_notice(const char *message, bool error)
{
    return SDL_ShowSimpleMessageBox(
        error ? SDL_MESSAGEBOX_ERROR : SDL_MESSAGEBOX_INFORMATION,
        "Mink", message, NULL);
}

int mink_confirm(const char *message)
{
    const SDL_MessageBoxButtonData buttons[] = {
        {SDL_MESSAGEBOX_BUTTON_ESCAPEKEY_DEFAULT | SDL_MESSAGEBOX_BUTTON_RETURNKEY_DEFAULT,
         0, "Cancelar"},
        {0, 1, "Ejecutar"}
    };
    const SDL_MessageBoxData details = {
        .flags = SDL_MESSAGEBOX_WARNING,
        .title = "Mink",
        .message = message,
        .numbuttons = SDL_arraysize(buttons),
        .buttons = buttons
    };
    int choice = 0;
    if (!SDL_ShowMessageBox(&details, &choice)) return -1;
    return choice == 1;
}

static bool is_close(const MinkDisplay *display, const SDL_Event *event)
{
    return event->type == SDL_EVENT_QUIT ||
           (event->type == SDL_EVENT_WINDOW_CLOSE_REQUESTED &&
            event->window.windowID == SDL_GetWindowID(display->window));
}

static bool draw_home(MinkDisplay *display)
{
    SDL_Renderer *renderer = display->renderer;
    const SDL_FRect area = {48.0f, 112.0f, 544.0f, 176.0f};
    return SDL_SetRenderScale(renderer, 1.0f, 1.0f) &&
           mink_color(display, 17, 25, 37, 255) && mink_clear(display) &&
           mink_color(display, 81, 209, 184, 255) &&
           SDL_RenderRect(renderer, &area) &&
           SDL_SetRenderScale(renderer, 3.0f, 3.0f) &&
           SDL_RenderDebugText(renderer, 16.0f, 16.0f, "Mink") &&
           SDL_SetRenderScale(renderer, 2.0f, 2.0f) &&
           mink_color(display, 233, 241, 247, 255) &&
           SDL_RenderDebugText(renderer, 48.0f, 82.0f, "No hay archivos abiertos") &&
           SDL_RenderDebugText(renderer, 33.0f, 105.0f, "Arrastra una carpeta o un .mink") &&
           mink_present(display);
}

int mink_home(char **path)
{
    *path = NULL;
    MinkDisplay *display = mink_open("Mink", 640, 360);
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
    mink_close(display);
    if (result < 0) SDL_SetError("%s", error);
    return result;
}

void mink_free_path(char *path)
{
    SDL_free(path);
}

static const char *key_name(SDL_Scancode code)
{
    static const char *const letters[] = {
        "a", "b", "c", "d", "e", "f", "g", "h", "i", "j", "k", "l", "m",
        "n", "o", "p", "q", "r", "s", "t", "u", "v", "w", "x", "y", "z"
    };
    static const char *const digits[] = {"1", "2", "3", "4", "5", "6", "7", "8", "9", "0"};
    if (code >= SDL_SCANCODE_A && code <= SDL_SCANCODE_Z)
        return letters[code - SDL_SCANCODE_A];
    if (code >= SDL_SCANCODE_1 && code <= SDL_SCANCODE_0)
        return digits[code - SDL_SCANCODE_1];
    switch (code) {
    case SDL_SCANCODE_BACKSPACE: return "backspace";
    case SDL_SCANCODE_DOWN: return "down";
    case SDL_SCANCODE_RETURN: return "enter";
    case SDL_SCANCODE_ESCAPE: return "escape";
    case SDL_SCANCODE_LEFT: return "left";
    case SDL_SCANCODE_RIGHT: return "right";
    case SDL_SCANCODE_SPACE: return "space";
    case SDL_SCANCODE_TAB: return "tab";
    case SDL_SCANCODE_UP: return "up";
    default: return NULL;
    }
}

int mink_next_event(MinkDisplay *display, const char **key)
{
    *key = NULL;
    SDL_Event event;
    if (!SDL_PollEvent(&event)) return MINK_NONE;
    if (is_close(display, &event)) return MINK_CLOSE;
    if (SDL_GetWindowFromEvent(&event) != display->window) return MINK_IGNORED;
    switch (event.type) {
    case SDL_EVENT_WINDOW_FOCUS_GAINED: return MINK_FOCUS;
    case SDL_EVENT_WINDOW_FOCUS_LOST: return MINK_BLUR;
    case SDL_EVENT_KEY_DOWN:
    case SDL_EVENT_KEY_UP:
        if (event.key.repeat) return MINK_IGNORED;
        *key = key_name(event.key.scancode);
        if (!*key) return MINK_IGNORED;
        return event.type == SDL_EVENT_KEY_DOWN ? MINK_PRESS : MINK_RELEASE;
    default: return MINK_IGNORED;
    }
}

bool mink_focused(MinkDisplay *display)
{
    return (SDL_GetWindowFlags(display->window) & SDL_WINDOW_INPUT_FOCUS) != 0;
}

bool mink_color(MinkDisplay *display, int r, int g, int b, int a)
{
    return SDL_SetRenderDrawColor(display->renderer, (Uint8)r, (Uint8)g,
                                  (Uint8)b, (Uint8)a);
}

bool mink_clear(MinkDisplay *display)
{
    return SDL_RenderClear(display->renderer);
}

bool mink_fill(MinkDisplay *display, float x, float y, float w, float h)
{
    SDL_FRect rect = {x, y, w, h};
    return SDL_RenderFillRect(display->renderer, &rect);
}

bool mink_present(MinkDisplay *display)
{
    return SDL_RenderPresent(display->renderer);
}
