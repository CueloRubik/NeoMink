#include "sdl_bridge.h"
#include "text_linux.h"
#include <SDL3/SDL.h>

struct NeoFerretDisplay {
    SDL_Window *window;
    SDL_Renderer *renderer;
    NeoFerretTextCache text;
    int logical_width, logical_height;
    bool focused, pointer_inside;
    float mouse_x, mouse_y;
    unsigned int held_buttons, pressed_buttons, released_buttons;
};

static void clear_pointer(NeoFerretDisplay *display)
{
    display->released_buttons |= display->held_buttons;
    display->held_buttons = 0;
    display->pointer_inside = false;
}

static void update_pointer(NeoFerretDisplay *display, float x, float y)
{
    float logical_x, logical_y;
    if (!display->focused ||
        !SDL_RenderCoordinatesFromWindow(display->renderer, x, y, &logical_x, &logical_y) ||
        !(logical_x >= 0 && logical_y >= 0 &&
          logical_x < display->logical_width && logical_y < display->logical_height)) {
        clear_pointer(display);
        return;
    }
    display->mouse_x = logical_x;
    display->mouse_y = logical_y;
    display->pointer_inside = true;
}

NeoFerretDisplay *neoferret_open(const char *title, int width, int height)
{
    if (!SDL_Init(SDL_INIT_VIDEO)) {
        return NULL;
    }
    NeoFerretDisplay *display = SDL_calloc(1, sizeof(*display));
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
        neoferret_close(display);
        SDL_SetError("%s", message);
        return NULL;
    }
    display->logical_width = width;
    display->logical_height = height;
    display->focused = (SDL_GetWindowFlags(display->window) & SDL_WINDOW_INPUT_FOCUS) != 0;
    if (SDL_GetMouseFocus() == display->window) {
        float x, y;
        SDL_GetMouseState(&x, &y);
        update_pointer(display, x, y);
    }
    return display;
}

void neoferret_close(NeoFerretDisplay *display)
{
    neoferret_text_close(&display->text);
    if (display->renderer) SDL_DestroyRenderer(display->renderer);
    if (display->window) SDL_DestroyWindow(display->window);
    SDL_free(display);
    SDL_Quit();
}

const char *neoferret_error(void)
{
    return SDL_GetError();
}

bool neoferret_notice(const char *message, bool error)
{
    return SDL_ShowSimpleMessageBox(
        error ? SDL_MESSAGEBOX_ERROR : SDL_MESSAGEBOX_INFORMATION,
        "NeoFerret", message, NULL);
}

int neoferret_confirm(const char *message)
{
    const SDL_MessageBoxButtonData buttons[] = {
        {SDL_MESSAGEBOX_BUTTON_ESCAPEKEY_DEFAULT | SDL_MESSAGEBOX_BUTTON_RETURNKEY_DEFAULT,
         0, "Cancelar"},
        {0, 1, "Ejecutar"}
    };
    const SDL_MessageBoxData details = {
        .flags = SDL_MESSAGEBOX_WARNING,
        .title = "NeoFerret",
        .message = message,
        .numbuttons = SDL_arraysize(buttons),
        .buttons = buttons
    };
    int choice = 0;
    if (!SDL_ShowMessageBox(&details, &choice)) return -1;
    return choice == 1;
}

static bool is_close(const NeoFerretDisplay *display, const SDL_Event *event)
{
    return event->type == SDL_EVENT_QUIT ||
           (event->type == SDL_EVENT_WINDOW_CLOSE_REQUESTED &&
            event->window.windowID == SDL_GetWindowID(display->window));
}

static bool home_block(NeoFerretDisplay *display, float x, float y, float w, float h, SDL_Color color)
{
    return neoferret_color(display, color.r, color.g, color.b, color.a) &&
           neoferret_fill(display, x, y, w, h);
}

static bool draw_home(NeoFerretDisplay *display)
{
    const SDL_Color paper = {245, 247, 252, 255}, white = {255, 255, 255, 255};
    const SDL_Color ink = {31, 39, 58, 255}, muted = {82, 94, 117, 255};
    const SDL_Color accent = {77, 65, 161, 255}, soft = {232, 232, 248, 255};
    return neoferret_color(display, paper.r, paper.g, paper.b, 255) && neoferret_clear(display) &&
           home_block(display, 0, 0, 640, 76, white) &&
           home_block(display, 32, 28, 7, 22, accent) &&
           neoferret_label(display->renderer, &display->text, "NeoFerret", 54, 20, 26, ink) &&
           neoferret_label(display->renderer, &display->text, "Abre un proyecto", 32, 101, 28, ink) &&
           neoferret_label(display->renderer, &display->text, "Selecciona una carpeta o un paquete de NeoFerret.", 32, 147, 16, muted) &&
           home_block(display, 32, 194, 160, 46, accent) &&
           home_block(display, 204, 194, 158, 46, soft) &&
           neoferret_label(display->renderer, &display->text, "Abrir archivo", 51, 205, 17, white) &&
           neoferret_label(display->renderer, &display->text, "Abrir carpeta", 223, 205, 17, accent) &&
           home_block(display, 32, 265, 576, 55, white) &&
           neoferret_label(display->renderer, &display->text, "También puedes arrastrar aquí un archivo .nfp o una carpeta.", 48, 281, 16, muted) &&
           neoferret_present(display);
}

static const char *home_action(NeoFerretDisplay *display, const SDL_Event *event)
{
    if (event->type != SDL_EVENT_MOUSE_BUTTON_UP || event->button.button != SDL_BUTTON_LEFT ||
        event->button.windowID != SDL_GetWindowID(display->window)) return NULL;
    float x, y;
    if (!SDL_RenderCoordinatesFromWindow(display->renderer, event->button.x, event->button.y, &x, &y) ||
        !(y >= 194 && y < 240)) return NULL;
    if (x >= 32 && x < 192) return "::file";
    if (x >= 204 && x < 362) return "::folder";
    return NULL;
}

int neoferret_home(char **path)
{
    *path = NULL;
    NeoFerretDisplay *display = neoferret_open("NeoFerret", 640, 360);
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
            const char *action = home_action(display, &event);
            if (action) {
                *path = SDL_strdup(action);
                if (*path) result = 1;
                else SDL_OutOfMemory();
                break;
            }
            if (event.type == SDL_EVENT_WINDOW_EXPOSED && !draw_home(display)) break;
        }
    }
    char error[512];
    SDL_strlcpy(error, SDL_GetError(), sizeof(error));
    neoferret_close(display);
    if (result < 0) SDL_SetError("%s", error);
    return result;
}

void neoferret_free_path(char *path)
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

int neoferret_next_event(NeoFerretDisplay *display, const char **key)
{
    *key = NULL;
    SDL_Event event;
    if (!SDL_PollEvent(&event)) return NEOFERRET_NONE;
    if (is_close(display, &event)) return NEOFERRET_CLOSE;
    if (SDL_GetWindowFromEvent(&event) != display->window) return NEOFERRET_IGNORED;
    switch (event.type) {
    case SDL_EVENT_WINDOW_FOCUS_GAINED:
        display->focused = true;
        return NEOFERRET_FOCUS;
    case SDL_EVENT_WINDOW_FOCUS_LOST:
        display->focused = false;
        clear_pointer(display);
        return NEOFERRET_BLUR;
    case SDL_EVENT_WINDOW_MOUSE_LEAVE:
        clear_pointer(display);
        return NEOFERRET_IGNORED;
    case SDL_EVENT_MOUSE_MOTION:
        update_pointer(display, event.motion.x, event.motion.y);
        return NEOFERRET_IGNORED;
    case SDL_EVENT_MOUSE_BUTTON_DOWN:
    case SDL_EVENT_MOUSE_BUTTON_UP: {
        update_pointer(display, event.button.x, event.button.y);
        if (event.button.button < SDL_BUTTON_LEFT || event.button.button > SDL_BUTTON_RIGHT)
            return NEOFERRET_IGNORED;
        unsigned int mask = SDL_BUTTON_MASK(event.button.button);
        if (event.type == SDL_EVENT_MOUSE_BUTTON_DOWN && display->pointer_inside &&
            !(display->held_buttons & mask)) {
            display->held_buttons |= mask;
            display->pressed_buttons |= mask;
        } else if (event.type == SDL_EVENT_MOUSE_BUTTON_UP && (display->held_buttons & mask)) {
            display->held_buttons &= ~mask;
            display->released_buttons |= mask;
        }
        return NEOFERRET_IGNORED;
    }
    case SDL_EVENT_KEY_DOWN:
    case SDL_EVENT_KEY_UP:
        if (event.key.repeat) return NEOFERRET_IGNORED;
        *key = key_name(event.key.scancode);
        if (!*key) return NEOFERRET_IGNORED;
        return event.type == SDL_EVENT_KEY_DOWN ? NEOFERRET_PRESS : NEOFERRET_RELEASE;
    default: return NEOFERRET_IGNORED;
    }
}

bool neoferret_focused(NeoFerretDisplay *display)
{
    return (SDL_GetWindowFlags(display->window) & SDL_WINDOW_INPUT_FOCUS) != 0;
}

void neoferret_begin_input(NeoFerretDisplay *display)
{
    display->pressed_buttons = 0;
    display->released_buttons = 0;
}

bool neoferret_pointer(NeoFerretDisplay *display, float *x, float *y)
{
    *x = display->pointer_inside ? display->mouse_x : -1.0f;
    *y = display->pointer_inside ? display->mouse_y : -1.0f;
    return display->pointer_inside;
}

unsigned int neoferret_mouse_buttons(NeoFerretDisplay *display, int state)
{
    switch (state) {
    case 0: return display->held_buttons;
    case 1: return display->pressed_buttons;
    case 2: return display->released_buttons;
    default: return 0;
    }
}

bool neoferret_color(NeoFerretDisplay *display, int r, int g, int b, int a)
{
    return SDL_SetRenderDrawColor(display->renderer, (Uint8)r, (Uint8)g,
                                  (Uint8)b, (Uint8)a);
}

bool neoferret_clear(NeoFerretDisplay *display)
{
    return SDL_RenderClear(display->renderer);
}

bool neoferret_fill(NeoFerretDisplay *display, float x, float y, float w, float h)
{
    SDL_FRect rect = {x, y, w, h};
    return SDL_RenderFillRect(display->renderer, &rect);
}

bool neoferret_present(NeoFerretDisplay *display)
{
    return SDL_RenderPresent(display->renderer);
}

SDL_Texture *neoferret_texture(NeoFerretDisplay *display, int w, int h, void *rgb)
{
    SDL_Surface *surface = SDL_CreateSurfaceFrom(w, h, SDL_PIXELFORMAT_RGB24, rgb, w * 3);
    if (!surface) return NULL;
    SDL_Texture *texture = SDL_CreateTextureFromSurface(display->renderer, surface);
    SDL_DestroySurface(surface);
    if (texture && !SDL_SetTextureScaleMode(texture, SDL_SCALEMODE_NEAREST)) {
        SDL_DestroyTexture(texture);
        return NULL;
    }
    return texture;
}

void neoferret_texture_destroy(SDL_Texture *texture)
{
    SDL_DestroyTexture(texture);
}

bool neoferret_texture_draw(NeoFerretDisplay *display, SDL_Texture *texture, const float *source, float x, float y, float w, float h)
{
    SDL_FRect destination = {x, y, w, h};
    SDL_FRect region;
    if (source) {
        region = (SDL_FRect){source[0], source[1], source[2], source[3]};
    }
    return SDL_RenderTexture(display->renderer, texture, source ? &region : NULL, &destination);
}

bool neoferret_text(NeoFerretDisplay *display, const char *text, float x, float y, int scale)
{
    SDL_Color color;
    if (!SDL_GetRenderDrawColor(display->renderer, &color.r, &color.g, &color.b, &color.a))
        return false;
    return neoferret_label(display->renderer, &display->text, text, x, y, scale * 12, color);
}
