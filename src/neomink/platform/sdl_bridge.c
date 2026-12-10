#include "sdl_bridge.h"
#include "text_linux.h"
#include "home_linux.h"
#include <SDL3/SDL.h>

struct NeoMinkDisplay {
    SDL_Window *window;
    SDL_Renderer *renderer;
    SDL_Texture *scene;
    float scene_scale_x, scene_scale_y;
    NeoMinkTextCache text;
    int logical_width, logical_height;
    bool focused, pointer_inside, text_enabled, project_drop, smooth;
    SDL_Keymod modifiers;
    float mouse_x, mouse_y;
    float wheel_x, wheel_y;
    unsigned int held_buttons, pressed_buttons, released_buttons;
};

/* A modal picker shares SDL with the workspace on the UI thread. */
static unsigned int open_displays;

static void release_video(void)
{
    if (open_displays == 0) SDL_Quit();
    else SDL_QuitSubSystem(SDL_INIT_VIDEO);
}

static void window_text_density(NeoMinkDisplay *display)
{
    display->text.raster_scale = SDL_GetWindowPixelDensity(display->window) >= 1.5f ? 2 : 1;
}

static void clear_pointer(NeoMinkDisplay *display)
{
    display->released_buttons |= display->held_buttons;
    display->held_buttons = 0;
    display->pointer_inside = false;
}

static void update_pointer(NeoMinkDisplay *display, float x, float y)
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

NeoMinkDisplay *neomink_open(const char *title, int width, int height, bool resizable)
{
    if (!SDL_InitSubSystem(SDL_INIT_VIDEO)) {
        return NULL;
    }
    NeoMinkDisplay *display = SDL_calloc(1, sizeof(*display));
    if (!display) {
        SDL_OutOfMemory();
        release_video();
        return NULL;
    }
    ++open_displays;
    SDL_WindowFlags flags = SDL_WINDOW_HIGH_PIXEL_DENSITY | (resizable ? SDL_WINDOW_RESIZABLE : 0);
    if (!SDL_CreateWindowAndRenderer(title, width, height, flags,
                                     &display->window, &display->renderer) ||
        !SDL_SetRenderLogicalPresentation(display->renderer, width, height,
                                          SDL_LOGICAL_PRESENTATION_LETTERBOX) ||
        !SDL_SetRenderDrawBlendMode(display->renderer, SDL_BLENDMODE_BLEND)) {
        char message[512];
        SDL_strlcpy(message, SDL_GetError(), sizeof(message));
        neomink_close(display);
        SDL_SetError("%s", message);
        return NULL;
    }
    display->logical_width = width;
    display->logical_height = height;
    window_text_density(display);
    display->focused = (SDL_GetWindowFlags(display->window) & SDL_WINDOW_INPUT_FOCUS) != 0;
    if (SDL_GetMouseFocus() == display->window) {
        float x, y;
        SDL_GetMouseState(&x, &y);
        update_pointer(display, x, y);
    }
    return display;
}

void neomink_maximize(NeoMinkDisplay *display)
{
    SDL_MaximizeWindow(display->window);
}

bool neomink_workspace_size(NeoMinkDisplay *display, int *width, int *height)
{
    int w, h;
    if (!SDL_GetWindowSize(display->window, &w, &h)) return false;
    w = SDL_max(920, w);
    h = SDL_max(580, h);
    if ((w != display->logical_width || h != display->logical_height) &&
        !SDL_SetRenderLogicalPresentation(display->renderer, w, h, SDL_LOGICAL_PRESENTATION_LETTERBOX))
        return false;
    display->logical_width = *width = w;
    display->logical_height = *height = h;
    window_text_density(display);
    return true;
}

void neomink_set_smoothing(NeoMinkDisplay *display, bool enabled)
{
    display->smooth = enabled;
    if (!enabled || display->scene) return;
    /* Aim for 2× while keeping the additional RGBA target within 16 MiB.
       At sizes where the budget provides little gain, render directly. */
    const float width = display->logical_width, height = display->logical_height;
    const float budget = SDL_sqrtf((4.f * 1024 * 1024) / (width * height));
    const float texture_limit = 4096.f / SDL_max(width, height);
    const float scale = SDL_min(2.f, SDL_min(budget, texture_limit));
    if (scale < 1.25f) return;
    const int w = (int)(width * scale), h = (int)(height * scale);
    if (w * h > 4 * 1024 * 1024) return;
    SDL_Texture *scene = SDL_CreateTexture(display->renderer, SDL_PIXELFORMAT_RGBA8888,
                                           SDL_TEXTUREACCESS_TARGET, w, h);
    if (!scene) return;
    if (!SDL_SetTextureBlendMode(scene, SDL_BLENDMODE_NONE) ||
        !SDL_SetTextureScaleMode(scene, SDL_SCALEMODE_LINEAR)) {
        SDL_DestroyTexture(scene);
        return;
    }
    display->scene = scene;
    display->scene_scale_x = w / width;
    display->scene_scale_y = h / height;
}

bool neomink_smoothing_active(NeoMinkDisplay *display)
{
    return display->smooth && display->scene;
}

bool neomink_begin_frame(NeoMinkDisplay *display)
{
    if (!neomink_smoothing_active(display)) {
        window_text_density(display);
        return true;
    }
    display->text.raster_scale = 2;
    return SDL_SetRenderTarget(display->renderer, display->scene) &&
           SDL_SetRenderLogicalPresentation(display->renderer, 0, 0, SDL_LOGICAL_PRESENTATION_DISABLED) &&
           SDL_SetRenderScale(display->renderer, display->scene_scale_x, display->scene_scale_y);
}

bool neomink_resolve_frame(NeoMinkDisplay *display)
{
    if (!display->scene || !SDL_GetRenderTarget(display->renderer)) return true;
    const SDL_FRect destination = {0, 0, display->logical_width, display->logical_height};
    return SDL_SetRenderTarget(display->renderer, NULL) &&
           SDL_SetRenderDrawColor(display->renderer, 0, 0, 0, 255) &&
           SDL_RenderClear(display->renderer) &&
           SDL_RenderTexture(display->renderer, display->scene, NULL, &destination);
}

void neomink_set_window_icon(NeoMinkDisplay *display, const char *path)
{
    neomink_home_logo(display->window, NULL, path);
}

void neomink_close(NeoMinkDisplay *display)
{
    neomink_text_close(&display->text);
    if (display->scene) SDL_DestroyTexture(display->scene);
    if (display->renderer) SDL_DestroyRenderer(display->renderer);
    if (display->window) SDL_DestroyWindow(display->window);
    SDL_free(display);
    --open_displays;
    release_video();
}

const char *neomink_error(void)
{
    return SDL_GetError();
}

bool neomink_notice(const char *message, bool error)
{
    return SDL_ShowSimpleMessageBox(
        error ? SDL_MESSAGEBOX_ERROR : SDL_MESSAGEBOX_INFORMATION,
        "NeoMink", message, NULL);
}

int neomink_confirm(const char *message, const char *action)
{
    const SDL_MessageBoxButtonData buttons[] = {
        {SDL_MESSAGEBOX_BUTTON_ESCAPEKEY_DEFAULT | SDL_MESSAGEBOX_BUTTON_RETURNKEY_DEFAULT,
         0, "Cancel"},
        {0, 1, action}
    };
    const SDL_MessageBoxData details = {
        .flags = SDL_MESSAGEBOX_WARNING,
        .title = "NeoMink",
        .message = message,
        .numbuttons = SDL_arraysize(buttons),
        .buttons = buttons
    };
    int choice = 0;
    if (!SDL_ShowMessageBox(&details, &choice)) return -1;
    return choice == 1;
}

static bool is_close(const NeoMinkDisplay *display, const SDL_Event *event)
{
    return event->type == SDL_EVENT_QUIT ||
           (event->type == SDL_EVENT_WINDOW_CLOSE_REQUESTED &&
            event->window.windowID == SDL_GetWindowID(display->window));
}

static int home_hit(NeoMinkDisplay *display, float x, float y, int count)
{
    float logical_x, logical_y;
    if (!SDL_RenderCoordinatesFromWindow(display->renderer, x, y, &logical_x, &logical_y))
        return -1;
    return neomink_home_hit(logical_x, logical_y, count);
}

int neomink_home(char **path, const char *version, const char *icon, const char *const *recent, int count)
{
    static const char *const actions[] = {"::new", "::file", "::folder",
        "::recent:0", "::recent:1", "::recent:2", "::recent:3"};
    *path = NULL;
    if (count < 0 || count > HOME_RECENT_MAX) {
        SDL_SetError("Invalid recent project count");
        return -1;
    }
    NeoMinkDisplay *display = neomink_open("NeoMink", HOME_WIDTH, HOME_HEIGHT, true);
    if (!display) return -1;

    SDL_SetWindowMinimumSize(display->window, 700, 434);
    SDL_SetEventEnabled(SDL_EVENT_DROP_FILE, true);
    const SDL_WindowID window = SDL_GetWindowID(display->window);
    SDL_Texture *logo = neomink_home_logo(display->window, display->renderer, icon);
    const int choices = HOME_PRIMARY + count;
    int result = -1, focus = 0, hover = -1;
    bool drop = false;
    SDL_Event event;
    bool redraw = true;
    while (true) {
        if (redraw && !neomink_draw_home(display->renderer, &display->text, logo, version, recent, count,
                                         focus, hover, drop)) break;
        if (!SDL_WaitEvent(&event)) break;
        redraw = false;
        if (is_close(display, &event)) {
            result = 0;
            break;
        }
        if (SDL_GetWindowFromEvent(&event) != display->window) continue;
        const char *action = NULL;
        const int last_focus = focus, last_hover = hover;
        const bool last_drop = drop;
        switch (event.type) {
        case SDL_EVENT_DROP_BEGIN: drop = true; break;
        case SDL_EVENT_DROP_COMPLETE: drop = false; break;
        case SDL_EVENT_DROP_FILE:
            if (event.drop.data && event.drop.data[0]) action = event.drop.data;
            break;
        case SDL_EVENT_WINDOW_MOUSE_LEAVE: hover = -1; break;
        case SDL_EVENT_MOUSE_MOTION:
            hover = home_hit(display, event.motion.x, event.motion.y, count);
            break;
        case SDL_EVENT_MOUSE_BUTTON_UP:
            if (event.button.button == SDL_BUTTON_LEFT) {
                const int hit = home_hit(display, event.button.x, event.button.y, count);
                if (hit >= 0) action = actions[hit];
            }
            break;
        case SDL_EVENT_KEY_DOWN:
            if (event.key.repeat || event.key.windowID != window) break;
            switch (event.key.scancode) {
            case SDL_SCANCODE_ESCAPE: result = 0; break;
            case SDL_SCANCODE_TAB:
                focus = (focus + ((event.key.mod & SDL_KMOD_SHIFT) ? choices - 1 : 1)) % choices;
                break;
            case SDL_SCANCODE_LEFT: case SDL_SCANCODE_UP:
                focus = (focus + choices - 1) % choices;
                break;
            case SDL_SCANCODE_RIGHT: case SDL_SCANCODE_DOWN:
                focus = (focus + 1) % choices;
                break;
            case SDL_SCANCODE_RETURN: case SDL_SCANCODE_SPACE: action = actions[focus]; break;
            default: break;
            }
            break;
        default: break;
        }
        redraw = last_focus != focus || last_hover != hover || last_drop != drop ||
                 event.type == SDL_EVENT_WINDOW_EXPOSED || event.type == SDL_EVENT_WINDOW_RESIZED;
        if (result == 0) break;
        if (action) {
            *path = SDL_strdup(action);
            if (*path) result = 1;
            else SDL_OutOfMemory();
            break;
        }
    }

    char error[512];
    SDL_strlcpy(error, SDL_GetError(), sizeof(error));
    if (logo) SDL_DestroyTexture(logo);
    neomink_close(display);
    if (result < 0) SDL_SetError("%s", error);
    return result;
}

enum { TEMPLATE_LEFT = 24, TEMPLATE_TOP = 58, TEMPLATE_WIDTH = 432, TEMPLATE_ROW = 39 };

static bool draw_templates(NeoMinkDisplay *display, const char *const *labels, int count, int focus)
{
    SDL_Renderer *r = display->renderer;
    const SDL_Color ink = {248, 247, 243, 255};
    if (!SDL_SetRenderDrawColor(r, 25, 27, 32, 255) || !SDL_RenderClear(r) ||
        !neomink_label(r, &display->text, "Choose a template", 24, 18, 22, ink))
        return false;

    for (int i = 0; i < count; ++i) {
        const int top = TEMPLATE_TOP + i * TEMPLATE_ROW;
        if (i == focus) {
            const SDL_FRect row = {TEMPLATE_LEFT, top, TEMPLATE_WIDTH, TEMPLATE_ROW - 3};
            if (!SDL_SetRenderDrawColor(r, 82, 49, 34, 255) || !SDL_RenderFillRect(r, &row))
                return false;
        }
        if (!neomink_label(r, &display->text, labels[i], TEMPLATE_LEFT + 12, top + 6, 18, ink))
            return false;
    }
    return neomink_label(r, &display->text, "Arrow keys or Tab  /  Enter select  /  Esc cancel",
                          24, TEMPLATE_TOP + count * TEMPLATE_ROW + 10, 15, ink) &&
           SDL_RenderPresent(r);
}

int neomink_template_prompt(const char *const *labels, int count)
{
    if (count < 1 || count > 8) {
        SDL_SetError("Expected between one and eight templates");
        return -1;
    }
    NeoMinkDisplay *display = neomink_open("New NeoMink project", 480,
                                            TEMPLATE_TOP + count * TEMPLATE_ROW + 44, false);
    if (!display) return -1;
    int result = -1;
    int focus = 0;
    bool redraw = true;
    SDL_Event event;
    while ((!redraw || draw_templates(display, labels, count, focus)) && SDL_WaitEvent(&event)) {
        if (is_close(display, &event)) {
            result = 0;
            break;
        }
        if (SDL_GetWindowFromEvent(&event) != display->window) continue;
        redraw = event.type == SDL_EVENT_WINDOW_EXPOSED;
        if (event.type == SDL_EVENT_KEY_DOWN) {
            const SDL_Scancode key = event.key.scancode;
            if (key == SDL_SCANCODE_ESCAPE) { result = 0; break; }
            if (key == SDL_SCANCODE_RETURN || key == SDL_SCANCODE_KP_ENTER || key == SDL_SCANCODE_SPACE) {
                result = focus + 1;
                break;
            }
            if (key == SDL_SCANCODE_UP || key == SDL_SCANCODE_DOWN || key == SDL_SCANCODE_TAB) {
                const bool backwards = key == SDL_SCANCODE_UP ||
                    (key == SDL_SCANCODE_TAB && (event.key.mod & SDL_KMOD_SHIFT));
                focus = (focus + (backwards ? count - 1 : 1)) % count;
                redraw = true;
            }
        } else if (event.type == SDL_EVENT_MOUSE_BUTTON_UP && event.button.button == SDL_BUTTON_LEFT) {
            float x, y;
            if (SDL_RenderCoordinatesFromWindow(display->renderer, event.button.x, event.button.y, &x, &y) &&
                x >= TEMPLATE_LEFT && x < TEMPLATE_LEFT + TEMPLATE_WIDTH &&
                y >= TEMPLATE_TOP && y < TEMPLATE_TOP + count * TEMPLATE_ROW) {
                const int row = (int)(y - TEMPLATE_TOP);
                if (row % TEMPLATE_ROW < TEMPLATE_ROW - 3) {
                    result = row / TEMPLATE_ROW + 1;
                    break;
                }
            }
        }
    }
    char error[512];
    SDL_strlcpy(error, SDL_GetError(), sizeof(error));
    neomink_close(display);
    if (result < 0) SDL_SetError("%s", error);
    return result;
}

static void append_path(char *path, size_t capacity, const char *text)
{
    const size_t length = SDL_strlen(path);
    const size_t added = SDL_strlen(text);
    if (added < capacity - length && !SDL_strchr(text, '\n') && !SDL_strchr(text, '\r'))
        SDL_memcpy(path + length, text, added + 1);
}

int neomink_text_prompt(char **selected, const char *title, const char *hint, bool allow_empty)
{
    *selected = NULL;
    NeoMinkDisplay *display = neomink_open(title, 720, 182, false);
    if (!display) return -1;

    char path[4096] = {0};
    char error[512];
    const SDL_Color ink = {248, 247, 243, 255};
    const SDL_Rect field = {22, 69, 676, 40};
    int result = -1;
    bool redraw = true;
    SDL_Event event;
    if (!SDL_StartTextInput(display->window) ||
        !SDL_SetTextInputArea(display->window, &field, 0)) goto finished;

    while (true) {
        if (redraw) {
            SDL_Renderer *r = display->renderer;
            const size_t length = SDL_strlen(path);
            const char *visible = path + (length > 160 ? length - 160 : 0);
            while (((unsigned char)*visible & 0xc0) == 0x80) ++visible;
            float text_width = 0;
            if (!neomink_text_cursor(visible, 18, (int)SDL_strlen(visible), &text_width))
                break;
            const int offset = text_width > field.w - 18 ? (int)text_width - field.w + 18 : 0;
            const SDL_FRect outline = {22, 69, 676, 40};
            if (!SDL_SetRenderDrawColor(r, 25, 27, 32, 255) || !SDL_RenderClear(r) ||
                !neomink_label(r, &display->text, hint, 22, 23, 20, ink) ||
                !SDL_SetRenderDrawColor(r, 255, 132, 46, 255) || !SDL_RenderRect(r, &outline) ||
                !SDL_SetRenderClipRect(r, &field) ||
                !neomink_label(r, &display->text, visible, 30 - offset, 76, 18, ink) ||
                !SDL_SetRenderDrawColor(r, ink.r, ink.g, ink.b, ink.a) ||
                !SDL_RenderLine(r, 31 + text_width - offset, 78, 31 + text_width - offset, 101) ||
                !SDL_SetRenderClipRect(r, NULL) ||
                !neomink_label(r, &display->text,
                    "Ctrl+V paste  /  Ctrl+U clear  /  Enter confirm  /  Esc cancel", 22, 133, 16, ink) ||
                !SDL_RenderPresent(r)) break;
        }
        if (!SDL_WaitEvent(&event)) break;
        if (is_close(display, &event)) {
            result = 0;
            break;
        }
        if (SDL_GetWindowFromEvent(&event) != display->window) continue;
        redraw = true;
        if (event.type == SDL_EVENT_TEXT_INPUT) {
            append_path(path, sizeof(path), event.text.text);
        } else if (event.type == SDL_EVENT_KEY_DOWN) {
            switch (event.key.scancode) {
            case SDL_SCANCODE_ESCAPE:
                result = 0;
                goto finished;
            case SDL_SCANCODE_RETURN: case SDL_SCANCODE_KP_ENTER:
                if (!allow_empty && !path[0]) break;
                *selected = SDL_strdup(path);
                if (*selected) result = 1;
                else SDL_OutOfMemory();
                goto finished;
            case SDL_SCANCODE_BACKSPACE: {
                size_t end = SDL_strlen(path);
                if (end) {
                    do { --end; } while (end && ((unsigned char)path[end] & 0xc0) == 0x80);
                    path[end] = '\0';
                }
                break;
            }
            case SDL_SCANCODE_U:
                if (event.key.mod & SDL_KMOD_CTRL) path[0] = '\0';
                break;
            case SDL_SCANCODE_V:
                if (event.key.mod & SDL_KMOD_CTRL) {
                    char *clipboard = SDL_GetClipboardText();
                    if (clipboard) append_path(path, sizeof(path), clipboard);
                    SDL_free(clipboard);
                }
                break;
            default: break;
            }
        }
    }

finished:
    SDL_strlcpy(error, SDL_GetError(), sizeof(error));
    neomink_close(display);
    if (result < 0) SDL_SetError("%s", error);
    return result;
}

int neomink_path_prompt(char **selected, const char *title, const char *hint)
{
    return neomink_text_prompt(selected, title, hint, false);
}

void neomink_free_path(char *path)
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
    case SDL_SCANCODE_PAGEUP: return "pageup";
    case SDL_SCANCODE_PAGEDOWN: return "pagedown";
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

void neomink_enable_project_drop(NeoMinkDisplay *display)
{
    display->project_drop = true;
    SDL_SetEventEnabled(SDL_EVENT_DROP_FILE, true);
}

int neomink_next_event(NeoMinkDisplay *display, const char **value)
{
    *value = NULL;
    SDL_Event event;
    if (!SDL_PollEvent(&event)) return NEOMINK_NONE;
    if (is_close(display, &event)) return NEOMINK_CLOSE;
    if (SDL_GetWindowFromEvent(&event) != display->window) return NEOMINK_IGNORED;
    switch (event.type) {
    case SDL_EVENT_WINDOW_FOCUS_GAINED:
        display->focused = true;
        return NEOMINK_FOCUS;
    case SDL_EVENT_WINDOW_FOCUS_LOST:
        display->focused = false;
        display->modifiers = SDL_KMOD_NONE;
        display->wheel_x = display->wheel_y = 0.0f;
        clear_pointer(display);
        return NEOMINK_BLUR;
    case SDL_EVENT_WINDOW_MOUSE_LEAVE:
        clear_pointer(display);
        return NEOMINK_IGNORED;
    case SDL_EVENT_MOUSE_WHEEL: {
        update_pointer(display, event.wheel.mouse_x, event.wheel.mouse_y);
        if (display->pointer_inside) {
            float direction = event.wheel.direction == SDL_MOUSEWHEEL_FLIPPED ? -1.0f : 1.0f;
            display->wheel_x += direction * event.wheel.x;
            display->wheel_y += direction * event.wheel.y;
        }
        return NEOMINK_IGNORED;
    }
    case SDL_EVENT_MOUSE_MOTION:
        update_pointer(display, event.motion.x, event.motion.y);
        return NEOMINK_IGNORED;
    case SDL_EVENT_MOUSE_BUTTON_DOWN:
    case SDL_EVENT_MOUSE_BUTTON_UP: {
        update_pointer(display, event.button.x, event.button.y);
        if (event.button.button < SDL_BUTTON_LEFT || event.button.button > SDL_BUTTON_RIGHT)
            return NEOMINK_IGNORED;
        unsigned int mask = SDL_BUTTON_MASK(event.button.button);
        if (event.type == SDL_EVENT_MOUSE_BUTTON_DOWN && display->pointer_inside &&
            !(display->held_buttons & mask)) {
            display->held_buttons |= mask;
            display->pressed_buttons |= mask;
        } else if (event.type == SDL_EVENT_MOUSE_BUTTON_UP && (display->held_buttons & mask)) {
            display->held_buttons &= ~mask;
            display->released_buttons |= mask;
        }
        return NEOMINK_IGNORED;
    }
    case SDL_EVENT_DROP_FILE:
        if (!display->project_drop || !event.drop.data || !event.drop.data[0])
            return NEOMINK_IGNORED;
        *value = event.drop.data;
        return NEOMINK_DROP_FILE;
    case SDL_EVENT_TEXT_INPUT:
    case SDL_EVENT_TEXT_EDITING:
        if (!display->focused || !display->text_enabled) return NEOMINK_IGNORED;
        if (event.type == SDL_EVENT_TEXT_INPUT) {
            *value = event.text.text;
            return NEOMINK_ENTERED_TEXT;
        }
        *value = event.edit.text;
        return NEOMINK_EDITING_TEXT;
    case SDL_EVENT_KEY_DOWN:
    case SDL_EVENT_KEY_UP:
        if (!display->focused) return NEOMINK_IGNORED;
        display->modifiers = event.key.mod;
        if (display->project_drop && event.key.scancode == SDL_SCANCODE_F1) *value = "f1";
        else if (display->project_drop && event.key.scancode == SDL_SCANCODE_F6) *value = "f6";
        else *value = key_name(event.key.scancode);
        if (!*value) return NEOMINK_IGNORED;
        if (event.type == SDL_EVENT_KEY_UP) return NEOMINK_RELEASE;
        return event.key.repeat ? NEOMINK_REPEAT : NEOMINK_PRESS;
    default: return NEOMINK_IGNORED;
    }
}

bool neomink_text_input(NeoMinkDisplay *display, bool enabled)
{
    if (enabled == display->text_enabled) return true;
    if (!(enabled ? SDL_StartTextInput(display->window) : SDL_StopTextInput(display->window)))
        return false;
    display->text_enabled = enabled;
    return true;
}

bool neomink_text_input_area(NeoMinkDisplay *display, int x, int y, int w, int h, int cursor)
{
    float left, top, right, bottom, caret, caret_y;
    if (!SDL_RenderCoordinatesToWindow(display->renderer, x, y, &left, &top) ||
        !SDL_RenderCoordinatesToWindow(display->renderer, x + w, y + h, &right, &bottom) ||
        !SDL_RenderCoordinatesToWindow(display->renderer, x + cursor, y, &caret, &caret_y))
        return false;
    SDL_Rect area = {(int)left, (int)top, (int)right - (int)left, (int)bottom - (int)top};
    return SDL_SetTextInputArea(display->window, &area, (int)caret - area.x);
}

unsigned int neomink_modifiers(NeoMinkDisplay *display)
{
    unsigned int result = 0;
    if (display->modifiers & SDL_KMOD_SHIFT) result |= 1;
    if (display->modifiers & SDL_KMOD_CTRL) result |= 2;
    if (display->modifiers & SDL_KMOD_ALT) result |= 4;
    return result;
}

bool neomink_clip(NeoMinkDisplay *display, int x, int y, int w, int h)
{
    SDL_Rect rect = {x, y, w, h};
    return SDL_SetRenderClipRect(display->renderer, &rect);
}

bool neomink_unclip(NeoMinkDisplay *display)
{
    return SDL_SetRenderClipRect(display->renderer, NULL);
}

bool neomink_cursor_x(const char *text, int scale, int index, float *x)
{
    return neomink_text_cursor(text, scale * 12, index, x);
}

bool neomink_index_at(const char *text, int scale, float x, int *index)
{
    return neomink_text_index(text, scale * 12, x, index);
}

char *neomink_clipboard_text(void)
{
    return SDL_GetClipboardText();
}

bool neomink_set_clipboard_text(const char *text)
{
    return SDL_SetClipboardText(text);
}

bool neomink_focused(NeoMinkDisplay *display)
{
    return (SDL_GetWindowFlags(display->window) & SDL_WINDOW_INPUT_FOCUS) != 0;
}

void neomink_begin_input(NeoMinkDisplay *display)
{
    display->pressed_buttons = 0;
    display->released_buttons = 0;
    display->wheel_x = display->wheel_y = 0.0f;
}

float neomink_wheel_x(NeoMinkDisplay *display)
{
    return display->wheel_x;
}

float neomink_wheel_y(NeoMinkDisplay *display)
{
    return display->wheel_y;
}

bool neomink_pointer(NeoMinkDisplay *display, float *x, float *y)
{
    *x = display->pointer_inside ? display->mouse_x : -1.0f;
    *y = display->pointer_inside ? display->mouse_y : -1.0f;
    return display->pointer_inside;
}

unsigned int neomink_mouse_buttons(NeoMinkDisplay *display, int state)
{
    switch (state) {
    case 0: return display->held_buttons;
    case 1: return display->pressed_buttons;
    case 2: return display->released_buttons;
    default: return 0;
    }
}

bool neomink_color(NeoMinkDisplay *display, int r, int g, int b, int a)
{
    return SDL_SetRenderDrawColor(display->renderer, (Uint8)r, (Uint8)g,
                                  (Uint8)b, (Uint8)a);
}

bool neomink_clear(NeoMinkDisplay *display)
{
    return SDL_RenderClear(display->renderer);
}

bool neomink_fill(NeoMinkDisplay *display, float x, float y, float w, float h)
{
    SDL_FRect rect = {x, y, w, h};
    return SDL_RenderFillRect(display->renderer, &rect);
}

bool neomink_stroke(NeoMinkDisplay *display, float x, float y, float x2, float y2,
                     float width, int r, int g, int b, int a)
{
    const float dx = x2 - x, dy = y2 - y;
    const float length = SDL_sqrtf(dx * dx + dy * dy);
    if (length == 0) return true;
    const float nx = -dy / length, ny = dx / length;
    const float core = SDL_max(0, width * 0.5f - 0.5f);
    const float edge = width * 0.5f + 0.5f;
    const SDL_FColor color = {r / 255.f, g / 255.f, b / 255.f, SDL_min(width, 1.f) * a / 255.f};
    const SDL_FColor transparent = {color.r, color.g, color.b, 0};
    const float offsets[4] = {-edge, -core, core, edge};
    SDL_Vertex vertices[8];
    for (int i = 0; i < 4; ++i) {
        const SDL_FColor tint = i == 0 || i == 3 ? transparent : color;
        vertices[2 * i] = (SDL_Vertex){{x + nx * offsets[i], y + ny * offsets[i]}, tint, {0, 0}};
        vertices[2 * i + 1] = (SDL_Vertex){{x2 + nx * offsets[i], y2 + ny * offsets[i]}, tint, {0, 0}};
    }
    const int indices[18] = {0, 1, 2, 1, 3, 2, 2, 3, 4, 3, 5, 4, 4, 5, 6, 5, 7, 6};
    return SDL_RenderGeometry(display->renderer, NULL, vertices, 8, indices, 18);
}

bool neomink_circle(NeoMinkDisplay *display, float x, float y, float radius,
                     int r, int g, int b, int a)
{
    const int segments = SDL_clamp((int)(6.f * SDL_sqrtf(radius)), 12, 128);
    const SDL_FColor solid = {r / 255.f, g / 255.f, b / 255.f, a / 255.f};
    const SDL_FColor transparent = {solid.r, solid.g, solid.b, 0};
    /* Direct rendering uses a one-pixel coverage ramp. The supersampled
       canvas averages the edge during presentation. */
    const float fringe = SDL_GetRenderTarget(display->renderer) ? 0.5f : 1.f;
    const float inner = SDL_max(0.f, radius - fringe * 0.5f);
    const float outer = radius + fringe * 0.5f;
    SDL_Vertex vertices[1 + 2 * 128] = {{{x, y}, solid, {0, 0}}};
    int indices[9 * 128];
    for (int i = 0; i < segments; ++i) {
        const float angle = i * (6.28318530718f / segments);
        const float dx = SDL_cosf(angle), dy = SDL_sinf(angle);
        const int p = 1 + 2 * i, q = 1 + 2 * ((i + 1) % segments);
        vertices[p] = (SDL_Vertex){{x + dx * inner, y + dy * inner}, solid, {0, 0}};
        vertices[p + 1] = (SDL_Vertex){{x + dx * outer, y + dy * outer}, transparent, {0, 0}};
        const int faces[] = {0, p, q, p, p + 1, q + 1, p, q + 1, q};
        SDL_memcpy(indices + 9 * i, faces, sizeof(faces));
    }
    return SDL_RenderGeometry(display->renderer, NULL, vertices, 1 + 2 * segments, indices, 9 * segments);
}

bool neomink_present(NeoMinkDisplay *display)
{
    return neomink_resolve_frame(display) && SDL_RenderPresent(display->renderer);
}

static SDL_Texture *upload_texture(NeoMinkDisplay *display, int w, int h, void *pixels,
                                   SDL_PixelFormat format, int pitch)
{
    SDL_Surface *surface = SDL_CreateSurfaceFrom(w, h, format, pixels, pitch);
    if (!surface) return NULL;
    SDL_Texture *texture = SDL_CreateTextureFromSurface(display->renderer, surface);
    SDL_DestroySurface(surface);
    if (texture && (!SDL_SetTextureScaleMode(texture, SDL_SCALEMODE_NEAREST) ||
                    (format == SDL_PIXELFORMAT_RGBA32 && !SDL_SetTextureBlendMode(texture, SDL_BLENDMODE_BLEND)))) {
        SDL_DestroyTexture(texture);
        return NULL;
    }
    return texture;
}

SDL_Texture *neomink_texture(NeoMinkDisplay *display, int w, int h, void *rgb)
{
    return upload_texture(display, w, h, rgb, SDL_PIXELFORMAT_RGB24, w * 3);
}

SDL_Texture *neomink_texture_rgba(NeoMinkDisplay *display, int w, int h, void *rgba)
{
    return upload_texture(display, w, h, rgba, SDL_PIXELFORMAT_RGBA32, w * 4);
}

bool neomink_texture_filter(SDL_Texture *texture, bool linear)
{
    return SDL_SetTextureScaleMode(texture, linear ? SDL_SCALEMODE_LINEAR : SDL_SCALEMODE_NEAREST);
}

void neomink_texture_destroy(SDL_Texture *texture)
{
    SDL_DestroyTexture(texture);
}

bool neomink_texture_draw(NeoMinkDisplay *display, SDL_Texture *texture, const float *source, float x, float y, float w, float h)
{
    SDL_FRect destination = {x, y, w, h};
    SDL_FRect region;
    if (source) {
        region = (SDL_FRect){source[0], source[1], source[2], source[3]};
    }
    return SDL_RenderTexture(display->renderer, texture, source ? &region : NULL, &destination);
}

static bool draw_text(NeoMinkDisplay *display, const char *text, float x, float y,
                      int pixels, bool monospace)
{
    SDL_Color color;
    if (!SDL_GetRenderDrawColor(display->renderer, &color.r, &color.g, &color.b, &color.a))
        return false;
    if (monospace) {
        return neomink_label_monospace(display->renderer, &display->text, text, x, y, pixels, color);
    }
    return neomink_label(display->renderer, &display->text, text, x, y, pixels, color);
}

bool neomink_text(NeoMinkDisplay *display, const char *text, float x, float y, int scale)
{
    return draw_text(display, text, x, y, scale * 12, false);
}

bool neomink_ui_text(NeoMinkDisplay *display, const char *text, float x, float y, int pixels)
{
    return draw_text(display, text, x, y, pixels, false);
}

bool neomink_code_text(NeoMinkDisplay *display, const char *text, float x, float y, int pixels)
{
    return draw_text(display, text, x, y, pixels, true);
}

bool neomink_font_text(NeoMinkDisplay *display, NeoMinkFont *face,
                       const char *text, float x, float y, int pixels)
{
    SDL_Color color;
    if (!SDL_GetRenderDrawColor(display->renderer, &color.r, &color.g, &color.b, &color.a))
        return false;
    return neomink_label_font(display->renderer, &display->text, face, text, x, y, pixels, color);
}

void neomink_display_free_font(NeoMinkDisplay *display, NeoMinkFont *face)
{
    neomink_forget_font(&display->text, face);
    neomink_free_font(face);
}
