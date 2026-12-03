#include "sdl_bridge.h"
#include "text_linux.h"
#include <SDL3/SDL.h>

struct NeoFerretDisplay {
    SDL_Window *window;
    SDL_Renderer *renderer;
    NeoFerretTextCache text;
    int logical_width, logical_height;
    bool focused, pointer_inside, text_enabled;
    SDL_Keymod modifiers;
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

enum { HOME_ACTION_X = 46, HOME_ACTION_Y = 195, HOME_ACTION_WIDTH = 162,
       HOME_ACTION_HEIGHT = 48, HOME_ACTION_STEP = 176 };

static bool home_button(NeoFerretDisplay *display, int index, bool selected)
{
    const SDL_Color plum = {91, 56, 90, 255}, pale = {243, 231, 236, 255}, white = {255, 255, 255, 255};
    const float x = HOME_ACTION_X + index * HOME_ACTION_STEP;
    const char *label = index == 0 ? "Abrir archivo" : "Abrir carpeta";
    return home_block(display, x, HOME_ACTION_Y, HOME_ACTION_WIDTH, HOME_ACTION_HEIGHT, selected ? plum : pale) &&
           neoferret_label(display->renderer, &display->text, label, x + 23, HOME_ACTION_Y + 12, 17, selected ? white : plum);
}

static bool draw_home(NeoFerretDisplay *display, int selection)
{
    const SDL_Color paper = {247, 241, 235, 255}, card = {255, 252, 248, 255};
    const SDL_Color ink = {48, 34, 46, 255}, muted = {101, 79, 90, 255};
    const SDL_Color plum = {91, 56, 90, 255}, peach = {228, 155, 123, 255};
    return neoferret_color(display, paper.r, paper.g, paper.b, 255) && neoferret_clear(display) &&
           home_block(display, 22, 22, 596, 312, card) &&
           home_block(display, 46, 51, 6, 22, peach) &&
           neoferret_label(display->renderer, &display->text, "NeoFerret", 65, 46, 22, plum) &&
           neoferret_label(display->renderer, &display->text, "Abre tu proyecto", 46, 95, 32, ink) &&
           neoferret_label(display->renderer, &display->text, "Elige un archivo .nfapp o la carpeta de tu proyecto.", 46, 149, 17, muted) &&
           home_button(display, 0, selection == 0) &&
           home_button(display, 1, selection == 1) &&
           home_block(display, 46, 268, 547, 1, peach) &&
           neoferret_label(display->renderer, &display->text, "También puedes arrastrarlo aquí.", 46, 284, 16, muted) &&
           neoferret_present(display);
}

static const char *home_action(NeoFerretDisplay *display, const SDL_Event *event)
{
    if (event->type != SDL_EVENT_MOUSE_BUTTON_UP || event->button.button != SDL_BUTTON_LEFT ||
        event->button.windowID != SDL_GetWindowID(display->window)) return NULL;
    float x, y;
    if (!SDL_RenderCoordinatesFromWindow(display->renderer, event->button.x, event->button.y, &x, &y) ||
        !(y >= HOME_ACTION_Y && y < HOME_ACTION_Y + HOME_ACTION_HEIGHT)) return NULL;
    for (int i = 0; i < 2; i++) {
        const int left = HOME_ACTION_X + i * HOME_ACTION_STEP;
        if (x >= left && x < left + HOME_ACTION_WIDTH) return i == 0 ? "::file" : "::folder";
    }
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
    int selection = 0;
    if (draw_home(display, selection)) {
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
            if (event.type == SDL_EVENT_KEY_DOWN && !event.key.repeat &&
                event.key.windowID == SDL_GetWindowID(display->window)) {
                if (event.key.scancode == SDL_SCANCODE_TAB) {
                    selection = 1 - selection;
                    if (!draw_home(display, selection)) break;
                } else if (event.key.scancode == SDL_SCANCODE_RETURN) {
                    action = selection == 0 ? "::file" : "::folder";
                }
            }
            if (action) {
                *path = SDL_strdup(action);
                if (*path) result = 1;
                else SDL_OutOfMemory();
                break;
            }
            if (event.type == SDL_EVENT_WINDOW_EXPOSED && !draw_home(display, selection)) break;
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
    case SDL_SCANCODE_DELETE: return "delete";
    case SDL_SCANCODE_END: return "end";
    case SDL_SCANCODE_HOME: return "home";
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

int neoferret_next_event(NeoFerretDisplay *display, const char **value)
{
    *value = NULL;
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
        display->modifiers = SDL_KMOD_NONE;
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
    case SDL_EVENT_TEXT_INPUT:
    case SDL_EVENT_TEXT_EDITING:
        if (!display->focused || !display->text_enabled) return NEOFERRET_IGNORED;
        if (event.type == SDL_EVENT_TEXT_INPUT) {
            *value = event.text.text;
            return NEOFERRET_ENTERED_TEXT;
        }
        *value = event.edit.text;
        return NEOFERRET_EDITING_TEXT;
    case SDL_EVENT_KEY_DOWN:
    case SDL_EVENT_KEY_UP:
        if (!display->focused) return NEOFERRET_IGNORED;
        display->modifiers = event.key.mod;
        *value = key_name(event.key.scancode);
        if (!*value) return NEOFERRET_IGNORED;
        if (event.type == SDL_EVENT_KEY_UP) return NEOFERRET_RELEASE;
        return event.key.repeat ? NEOFERRET_REPEAT : NEOFERRET_PRESS;
    default: return NEOFERRET_IGNORED;
    }
}

bool neoferret_text_input(NeoFerretDisplay *display, bool enabled)
{
    if (enabled == display->text_enabled) return true;
    if (!(enabled ? SDL_StartTextInput(display->window) : SDL_StopTextInput(display->window)))
        return false;
    display->text_enabled = enabled;
    return true;
}

bool neoferret_text_input_area(NeoFerretDisplay *display, int x, int y, int w, int h, int cursor)
{
    float left, top, right, bottom, caret, caret_y;
    if (!SDL_RenderCoordinatesToWindow(display->renderer, x, y, &left, &top) ||
        !SDL_RenderCoordinatesToWindow(display->renderer, x + w, y + h, &right, &bottom) ||
        !SDL_RenderCoordinatesToWindow(display->renderer, x + cursor, y, &caret, &caret_y))
        return false;
    SDL_Rect area = {(int)left, (int)top, (int)right - (int)left, (int)bottom - (int)top};
    return SDL_SetTextInputArea(display->window, &area, (int)caret - area.x);
}

unsigned int neoferret_modifiers(NeoFerretDisplay *display)
{
    unsigned int result = 0;
    if (display->modifiers & SDL_KMOD_SHIFT) result |= 1;
    if (display->modifiers & SDL_KMOD_CTRL) result |= 2;
    if (display->modifiers & SDL_KMOD_ALT) result |= 4;
    return result;
}

bool neoferret_clip(NeoFerretDisplay *display, int x, int y, int w, int h)
{
    SDL_Rect rect = {x, y, w, h};
    return SDL_SetRenderClipRect(display->renderer, &rect);
}

bool neoferret_unclip(NeoFerretDisplay *display)
{
    return SDL_SetRenderClipRect(display->renderer, NULL);
}

bool neoferret_cursor_x(const char *text, int scale, int index, float *x)
{
    return neoferret_text_cursor(text, scale * 12, index, x);
}

bool neoferret_index_at(const char *text, int scale, float x, int *index)
{
    return neoferret_text_index(text, scale * 12, x, index);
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
