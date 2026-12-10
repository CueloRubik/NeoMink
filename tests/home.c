#include <assert.h>
#include <SDL3/SDL.h>
#include "sdl_bridge.h"
#include "home_linux.h"
#include "gamepads_linux.h"

static bool watch_window(void *action, SDL_Event *event)
{
    if (event->type != SDL_EVENT_WINDOW_SHOWN) return true;
    SDL_Event simulated = {0};
    if (action) {
        simulated.type = SDL_EVENT_DROP_FILE;
        simulated.drop.windowID = event->window.windowID;
        simulated.drop.data = "/tmp/NeoMink example/main.mink";
    } else {
        simulated.type = SDL_EVENT_WINDOW_CLOSE_REQUESTED;
        simulated.window.windowID = event->window.windowID;
    }
    assert(SDL_PushEvent(&simulated));
    return true;
}

static bool watch_prompt(void *submit, SDL_Event *event)
{
    if (event->type != SDL_EVENT_WINDOW_SHOWN) return true;
    const SDL_WindowID id = event->window.windowID;
    SDL_Event key = {.type = SDL_EVENT_KEY_DOWN};
    key.key.windowID = id;
    if (submit) {
        SDL_Event text = {.type = SDL_EVENT_TEXT_INPUT};
        text.text.windowID = id;
        text.text.text = "/tmp/Proyecto Café.minké";
        assert(SDL_PushEvent(&text));
        key.key.scancode = SDL_SCANCODE_BACKSPACE;
        assert(SDL_PushEvent(&key));
        key.key.scancode = SDL_SCANCODE_RETURN;
    } else {
        key.key.scancode = SDL_SCANCODE_ESCAPE;
    }
    assert(SDL_PushEvent(&key));
    return true;
}

static void test_path_prompt(void)
{
    char *selected = NULL;
    assert(SDL_Init(SDL_INIT_EVENTS));
    assert(SDL_AddEventWatch(watch_prompt, &selected));
    assert(neomink_path_prompt(&selected, "Open project", "Enter the project path") == 1);
    assert(selected && SDL_strcmp(selected, "/tmp/Proyecto Café.mink") == 0);
    neomink_free_path(selected);
    assert(SDL_Init(SDL_INIT_EVENTS));
    assert(SDL_AddEventWatch(watch_prompt, NULL));
    assert(neomink_path_prompt(&selected, "Open project", "Enter the project path") == 0);
    assert(!selected);
}

static void test_game_events(void)
{
    NeoMinkDisplay *display = neomink_open("Input test", 320, 240, false);
    assert(display);
    int count = 0;
    SDL_Window **windows = SDL_GetWindows(&count);
    assert(count == 1);
    SDL_WindowID id = SDL_GetWindowID(windows[0]);
    SDL_free(windows);
    SDL_FlushEvents(SDL_EVENT_FIRST, SDL_EVENT_LAST);

    SDL_Event focus = {.type = SDL_EVENT_WINDOW_FOCUS_GAINED};
    focus.window.windowID = id;
    assert(SDL_PushEvent(&focus));
    SDL_Event keyboard = {.type = SDL_EVENT_KEY_DOWN};
    keyboard.key.windowID = id;
    keyboard.key.scancode = SDL_SCANCODE_RIGHT;
    assert(SDL_PushEvent(&keyboard));
    keyboard.key.repeat = true;
    keyboard.key.mod = SDL_KMOD_LSHIFT | SDL_KMOD_RCTRL;
    assert(SDL_PushEvent(&keyboard));
    keyboard.type = SDL_EVENT_KEY_UP;
    keyboard.key.repeat = false;
    assert(SDL_PushEvent(&keyboard));
    focus.type = SDL_EVENT_WINDOW_FOCUS_LOST;
    assert(SDL_PushEvent(&focus));

    const char *key = NULL;
    assert(neomink_next_event(display, &key) == NEOMINK_FOCUS && !key);
    assert(neomink_next_event(display, &key) == NEOMINK_PRESS && SDL_strcmp(key, "right") == 0);
    assert(neomink_next_event(display, &key) == NEOMINK_REPEAT && SDL_strcmp(key, "right") == 0);
    assert(neomink_modifiers(display) == 3);
    assert(neomink_next_event(display, &key) == NEOMINK_RELEASE && SDL_strcmp(key, "right") == 0);
    assert(neomink_next_event(display, &key) == NEOMINK_BLUR && !key);
    assert(neomink_modifiers(display) == 0);
    neomink_close(display);
}
static void test_text_events(void)
{
    NeoMinkDisplay *display = neomink_open("Text input test", 320, 240, false);
    assert(display);
    SDL_Window **windows = SDL_GetWindows(NULL);
    SDL_Window *window = windows[0];
    SDL_free(windows);
    SDL_WindowID id = SDL_GetWindowID(window);

    assert(!SDL_TextInputActive(window));
    assert(neomink_text_input(display, true));
    assert(SDL_TextInputActive(window));
    assert(neomink_text_input_area(display, 30, 40, 150, 28, 14));
    SDL_Rect area;
    int cursor;
    assert(SDL_GetTextInputArea(window, &area, &cursor));
    assert(area.x == 30 && area.y == 40 && area.w == 150 && area.h == 28 && cursor == 14);
    SDL_FlushEvents(SDL_EVENT_FIRST, SDL_EVENT_LAST);

    SDL_Event focus = {.type = SDL_EVENT_WINDOW_FOCUS_GAINED};
    focus.window.windowID = id;
    SDL_Event editing = {.type = SDL_EVENT_TEXT_EDITING};
    editing.edit.windowID = id;
    editing.edit.text = "é";
    SDL_Event entry = {.type = SDL_EVENT_TEXT_INPUT};
    entry.text.windowID = id;
    entry.text.text = "café";
    assert(SDL_PushEvent(&focus));
    assert(SDL_PushEvent(&editing));
    assert(SDL_PushEvent(&entry));
    focus.type = SDL_EVENT_WINDOW_FOCUS_LOST;
    assert(SDL_PushEvent(&focus));
    assert(SDL_PushEvent(&entry));
    focus.type = SDL_EVENT_WINDOW_FOCUS_GAINED;
    assert(SDL_PushEvent(&focus));
    assert(SDL_PushEvent(&entry));
    const char *value;
    assert(neomink_next_event(display, &value) == NEOMINK_FOCUS);
    assert(neomink_next_event(display, &value) == NEOMINK_EDITING_TEXT && SDL_strcmp(value, "é") == 0);
    assert(neomink_next_event(display, &value) == NEOMINK_ENTERED_TEXT && SDL_strcmp(value, "café") == 0);
    assert(neomink_next_event(display, &value) == NEOMINK_BLUR);
    assert(neomink_next_event(display, &value) == NEOMINK_IGNORED && !value);
    assert(neomink_next_event(display, &value) == NEOMINK_FOCUS);
    assert(neomink_text_input(display, false));
    assert(!SDL_TextInputActive(window));
    assert(neomink_next_event(display, &value) == NEOMINK_IGNORED && !value);
    neomink_close(display);
}

static void test_clipboard(void)
{
    NeoMinkDisplay *display = neomink_open("Clipboard test", 320, 240, false);
    assert(display);
    assert(neomink_set_clipboard_text("Café"));
    char *value = neomink_clipboard_text();
    assert(value && SDL_strcmp(value, "Café") == 0);
    neomink_free_path(value);
    assert(neomink_set_clipboard_text(""));
    value = neomink_clipboard_text();
    assert(value && *value == '\0');
    neomink_free_path(value);
    neomink_close(display);
}

static void test_text_geometry(void)
{
    NeoMinkDisplay *display = neomink_open("Text geometry test", 96, 48, false);
    assert(display);
    float start, middle, end;
    int index;
    assert(neomink_cursor_x("éx", 1, 0, &start));
    assert(neomink_cursor_x("éx", 1, 2, &middle));
    assert(neomink_cursor_x("éx", 1, 3, &end));
    assert(start == 0 && middle > start && end > middle);
    assert(neomink_index_at("éx", 1, middle, &index) && index == 2);
    assert(neomink_index_at("éx", 1, -10, &index) && index == 0);
    assert(neomink_index_at("éx", 1, end + 10, &index) && index == 3);
    assert(neomink_index_at("", 1, 0, &index) && index == 0);

    assert(neomink_color(display, 0, 0, 0, 255));
    assert(neomink_clear(display));
    assert(neomink_clip(display, 20, 10, 30, 20));
    assert(neomink_color(display, 200, 20, 20, 255));
    assert(neomink_fill(display, 0, 0, 96, 48));
    assert(neomink_unclip(display));
    assert(neomink_color(display, 20, 200, 20, 255));
    assert(neomink_fill(display, 0, 0, 10, 10));
    SDL_Window **windows = SDL_GetWindows(NULL);
    SDL_Surface *pixels = SDL_RenderReadPixels(SDL_GetRenderer(windows[0]), NULL);
    SDL_free(windows);
    Uint8 r, g, b, a;
    assert(pixels && SDL_ReadSurfacePixel(pixels, 5, 5, &r, &g, &b, &a) && g == 200);
    assert(SDL_ReadSurfacePixel(pixels, 25, 15, &r, &g, &b, &a) && r == 200);
    assert(SDL_ReadSurfacePixel(pixels, 60, 15, &r, &g, &b, &a) && r == 0 && g == 0);
    SDL_DestroySurface(pixels);
    neomink_close(display);
}

static void test_texture_region(void)
{
    NeoMinkDisplay *display = neomink_open("Atlas test", 32, 32, false);
    assert(display);
    Uint8 rgb[] = {255, 0, 0, 0, 255, 0};
    SDL_Texture *texture = neomink_texture(display, 2, 1, rgb);
    assert(texture);
    const float region[] = {1, 0, 1, 1};
    assert(neomink_color(display, 0, 0, 0, 255));
    assert(neomink_clear(display));
    assert(neomink_texture_draw(display, texture, region, 0, 0, 16, 16));
    Uint8 rgba[] = {255, 0, 0, 0, 0, 0, 255, 128};
    SDL_Texture *alpha = neomink_texture_rgba(display, 2, 1, rgba);
    assert(alpha);
    assert(neomink_texture_draw(display, alpha, NULL, 16, 0, 16, 16));

    int count = 0;
    SDL_Window **windows = SDL_GetWindows(&count);
    assert(count == 1);
    SDL_Surface *pixels = SDL_RenderReadPixels(SDL_GetRenderer(windows[0]), NULL);
    assert(pixels);
    Uint8 r, g, b, a;
    assert(SDL_ReadSurfacePixel(pixels, 8, 8, &r, &g, &b, &a));
    assert(r == 0 && g == 255 && b == 0 && a == 255);
    assert(SDL_ReadSurfacePixel(pixels, 20, 8, &r, &g, &b, &a));
    assert(r == 0 && g == 0 && b == 0);
    assert(SDL_ReadSurfacePixel(pixels, 28, 8, &r, &g, &b, &a));
    assert(r == 0 && g == 0 && b >= 126 && b <= 129);
    neomink_texture_destroy(alpha);
    assert(SDL_ReadSurfacePixel(pixels, 20, 20, &r, &g, &b, &a));
    assert(r == 0 && g == 0 && b == 0 && a == 255);
    SDL_DestroySurface(pixels);
    SDL_free(windows);
    neomink_texture_destroy(texture);
    neomink_close(display);
}

static void test_mouse(void)
{
    NeoMinkDisplay *display = neomink_open("Mouse test", 320, 240, true);
    assert(display);
    int count = 0;
    SDL_Window **windows = SDL_GetWindows(&count);
    assert(count == 1);
    SDL_Window *window = windows[0];
    SDL_WindowID id = SDL_GetWindowID(window);
    SDL_free(windows);
    assert(SDL_GetWindowFlags(window) & SDL_WINDOW_RESIZABLE);
    assert(SDL_SetWindowSize(window, 640, 240));
    assert(SDL_SyncWindow(window));
    SDL_PumpEvents();
    SDL_FlushEvents(SDL_EVENT_FIRST, SDL_EVENT_LAST);

    SDL_Event focus = {.type = SDL_EVENT_WINDOW_FOCUS_GAINED};
    focus.window.windowID = id;
    SDL_Event motion = {.type = SDL_EVENT_MOUSE_MOTION};
    motion.motion.windowID = id;
    motion.motion.x = 320.0f;
    motion.motion.y = 90.0f;
    SDL_Event button = {.type = SDL_EVENT_MOUSE_BUTTON_DOWN};
    button.button.windowID = id;
    button.button.button = SDL_BUTTON_LEFT;
    button.button.x = motion.motion.x;
    button.button.y = motion.motion.y;

    assert(SDL_PushEvent(&focus));
    assert(SDL_PushEvent(&motion));
    assert(SDL_PushEvent(&button));
    const char *key = NULL;
    neomink_begin_input(display);
    assert(neomink_next_event(display, &key) == NEOMINK_FOCUS);
    assert(neomink_next_event(display, &key) == NEOMINK_IGNORED);
    float x, y;
    assert(neomink_pointer(display, &x, &y));
    assert(x > 159.5f && x < 160.5f && y > 89.5f && y < 90.5f);
    assert(neomink_next_event(display, &key) == NEOMINK_IGNORED);
    assert(neomink_mouse_buttons(display, 0) == SDL_BUTTON_LMASK);
    assert(neomink_mouse_buttons(display, 1) == SDL_BUTTON_LMASK);
    assert(neomink_mouse_buttons(display, 2) == 0);
    assert(neomink_next_event(display, &key) == NEOMINK_NONE);

    neomink_begin_input(display);
    assert(neomink_mouse_buttons(display, 1) == 0);
    assert(neomink_mouse_buttons(display, 0) == SDL_BUTTON_LMASK);
    motion.motion.x = 20.0f;
    assert(SDL_PushEvent(&motion));
    assert(neomink_next_event(display, &key) == NEOMINK_IGNORED);
    assert(!neomink_pointer(display, &x, &y) && x == -1.0f && y == -1.0f);
    assert(neomink_mouse_buttons(display, 0) == 0);
    assert(neomink_mouse_buttons(display, 2) == SDL_BUTTON_LMASK);
    assert(neomink_next_event(display, &key) == NEOMINK_NONE);

    neomink_begin_input(display);
    assert(SDL_PushEvent(&button));
    button.type = SDL_EVENT_MOUSE_BUTTON_UP;
    assert(SDL_PushEvent(&button));
    assert(neomink_next_event(display, &key) == NEOMINK_IGNORED);
    assert(neomink_next_event(display, &key) == NEOMINK_IGNORED);
    assert(neomink_mouse_buttons(display, 1) == SDL_BUTTON_LMASK);
    assert(neomink_mouse_buttons(display, 2) == SDL_BUTTON_LMASK);
    assert(neomink_mouse_buttons(display, 0) == 0);
    assert(neomink_next_event(display, &key) == NEOMINK_NONE);

    neomink_begin_input(display);
    SDL_Event wheel = {.type = SDL_EVENT_MOUSE_WHEEL};
    wheel.wheel.windowID = id;
    wheel.wheel.mouse_x = 320.0f;
    wheel.wheel.mouse_y = 90.0f;
    wheel.wheel.x = 0.5f;
    wheel.wheel.y = 1.25f;
    assert(SDL_PushEvent(&wheel));
    wheel.wheel.direction = SDL_MOUSEWHEEL_FLIPPED;
    wheel.wheel.x = 0.25f;
    wheel.wheel.y = -0.5f;
    assert(SDL_PushEvent(&wheel));
    wheel.wheel.mouse_x = 20.0f;
    assert(SDL_PushEvent(&wheel));
    assert(neomink_next_event(display, &key) == NEOMINK_IGNORED);
    assert(neomink_next_event(display, &key) == NEOMINK_IGNORED);
    assert(neomink_next_event(display, &key) == NEOMINK_IGNORED);
    assert(neomink_wheel_x(display) == 0.25f);
    assert(neomink_wheel_y(display) == 1.75f);
    assert(neomink_next_event(display, &key) == NEOMINK_NONE);
    neomink_begin_input(display);
    assert(neomink_wheel_x(display) == 0.0f);
    assert(neomink_wheel_y(display) == 0.0f);

    button.type = SDL_EVENT_MOUSE_BUTTON_DOWN;
    button.button.button = SDL_BUTTON_RIGHT;
    focus.type = SDL_EVENT_WINDOW_FOCUS_LOST;
    assert(SDL_PushEvent(&button));
    assert(SDL_PushEvent(&focus));
    assert(neomink_next_event(display, &key) == NEOMINK_IGNORED);
    assert(neomink_next_event(display, &key) == NEOMINK_BLUR);
    assert(!neomink_pointer(display, &x, &y));
    assert(neomink_mouse_buttons(display, 0) == 0);
    assert(neomink_mouse_buttons(display, 2) == SDL_BUTTON_RMASK);
    neomink_close(display);
}

static bool watch_keyboard_open(void *context, SDL_Event *event)
{
    (void)context;
    if (event->type == SDL_EVENT_WINDOW_SHOWN) {
        SDL_Event key = {.type = SDL_EVENT_KEY_DOWN};
        key.key.windowID = event->window.windowID;
        key.key.scancode = SDL_SCANCODE_TAB;
        key.key.mod = context ? SDL_KMOD_SHIFT : SDL_KMOD_NONE;
        assert(SDL_PushEvent(&key));
        key.key.scancode = SDL_SCANCODE_RETURN;
        assert(SDL_PushEvent(&key));
    }
    return true;
}

static bool watch_open(void *context, SDL_Event *event)
{
    (void)context;
    if (event->type == SDL_EVENT_WINDOW_SHOWN) {
        SDL_Event click = {.type = SDL_EVENT_MOUSE_BUTTON_UP};
        click.button.windowID = event->window.windowID;
        click.button.button = SDL_BUTTON_LEFT;
        click.button.x = 246;
        click.button.y = 360;
        assert(SDL_PushEvent(&click));
    }
    return true;
}

static void test_gamepads(void)
{
    assert(SDL_SetHint(SDL_HINT_JOYSTICK_ALLOW_BACKGROUND_EVENTS, "1"));
    NeoMinkGamepads *pads = neomink_gamepads_open();
    assert(pads);
    if (SDL_HasGamepad()) {
        neomink_gamepads_close(pads);
        return;
    }

    SDL_VirtualJoystickDesc desc;
    SDL_INIT_INTERFACE(&desc);
    desc.type = SDL_JOYSTICK_TYPE_GAMEPAD;
    desc.naxes = SDL_GAMEPAD_AXIS_COUNT;
    desc.nbuttons = NEOMINK_PAD_BUTTONS;
    desc.name = "NeoMink test pad";
    const SDL_JoystickID first = SDL_AttachVirtualJoystick(&desc);
    const SDL_JoystickID second = SDL_AttachVirtualJoystick(&desc);
    assert(first && second);
    SDL_Joystick *input = SDL_OpenJoystick(first);
    assert(input);

    neomink_gamepads_sample(pads, true);
    assert(neomink_pad_connected(pads, 0));
    assert(neomink_pad_connected(pads, 1));
    assert(!neomink_pad_connected(pads, 2));
    assert(SDL_SetJoystickVirtualAxis(input, SDL_GAMEPAD_AXIS_LEFTX, -32768));
    assert(SDL_SetJoystickVirtualButton(input, SDL_GAMEPAD_BUTTON_SOUTH, true));
    neomink_gamepads_sample(pads, true);
    const int first_slot = neomink_pad_axis(pads, 0, SDL_GAMEPAD_AXIS_LEFTX) == -1.0f ? 0 : 1;
    const int second_slot = 1 - first_slot;
    assert(neomink_pad_axis(pads, first_slot, SDL_GAMEPAD_AXIS_LEFTX) == -1.0f);
    assert(neomink_pad_button(pads, first_slot, SDL_GAMEPAD_BUTTON_SOUTH, NEOMINK_PAD_PRESSED));
    assert(!neomink_pad_button(pads, second_slot, SDL_GAMEPAD_BUTTON_SOUTH, NEOMINK_PAD_HELD));

    neomink_gamepads_sample(pads, true);
    assert(!neomink_pad_button(pads, first_slot, SDL_GAMEPAD_BUTTON_SOUTH, NEOMINK_PAD_PRESSED));
    assert(neomink_pad_button(pads, first_slot, SDL_GAMEPAD_BUTTON_SOUTH, NEOMINK_PAD_HELD));
    neomink_gamepads_sample(pads, false);
    assert(neomink_pad_button(pads, first_slot, SDL_GAMEPAD_BUTTON_SOUTH, NEOMINK_PAD_RELEASED));
    assert(neomink_pad_axis(pads, first_slot, SDL_GAMEPAD_AXIS_LEFTX) == 0.0f);

    neomink_gamepads_sample(pads, true);
    assert(neomink_pad_button(pads, first_slot, SDL_GAMEPAD_BUTTON_SOUTH, NEOMINK_PAD_HELD));
    SDL_CloseJoystick(input);
    assert(SDL_DetachVirtualJoystick(first));
    neomink_gamepads_sample(pads, true);
    assert(!neomink_pad_connected(pads, first_slot));
    assert(neomink_pad_connected(pads, second_slot));
    assert(neomink_pad_button(pads, first_slot, SDL_GAMEPAD_BUTTON_SOUTH, NEOMINK_PAD_RELEASED));
    assert(SDL_DetachVirtualJoystick(second));
    neomink_gamepads_close(pads);
}

static void test_home_logo(const char *icon)
{
    assert(SDL_Init(SDL_INIT_VIDEO));
    SDL_Window *window = NULL;
    SDL_Renderer *renderer = NULL;
    assert(SDL_CreateWindowAndRenderer("Launcher logo", 100, 100, SDL_WINDOW_HIDDEN,
                                       &window, &renderer));
    SDL_Texture *logo = neomink_home_logo(window, renderer, icon);
    float width, height;
    assert(logo && SDL_GetTextureSize(logo, &width, &height));
    assert(width == 128.0f && height == 128.0f);
    assert(!neomink_home_logo(window, renderer, ""));
    SDL_DestroyTexture(logo);
    SDL_DestroyRenderer(renderer);
    SDL_DestroyWindow(window);
    SDL_Quit();
}

static Uint8 render_edge(NeoMinkDisplay *display, SDL_Renderer *renderer, bool smooth)
{
    neomink_set_smoothing(display, smooth);
    assert(neomink_begin_frame(display));
    assert(neomink_color(display, 0, 0, 0, 255));
    assert(neomink_clear(display));
    assert(neomink_color(display, 255, 255, 255, 255));
    assert(neomink_fill(display, 10.5f, 8.f, 8.f, 7.f));
    assert(neomink_circle(display, 26.25f, 12.5f, 5.25f, 255, 100, 0, 180));
    assert(neomink_ui_text(display, "Aa", 1.f, 14.f, 8));
    if (smooth) {
        int width, height;
        assert(SDL_GetCurrentRenderOutputSize(renderer, &width, &height));
        assert(width == 64 && height == 48);
    }
    assert(neomink_resolve_frame(display));
    assert(SDL_GetRenderTarget(renderer) == NULL);
    const SDL_Rect sample = {10, 11, 1, 1};
    SDL_Surface *pixels = SDL_RenderReadPixels(renderer, &sample);
    if (!pixels) SDL_Log("Readback failed in %s mode: %s", smooth ? "smooth" : "direct", SDL_GetError());
    assert(pixels);
    Uint8 r, g, b, a;
    assert(SDL_ReadSurfacePixel(pixels, 0, 0, &r, &g, &b, &a));
    SDL_DestroySurface(pixels);
    return r;
}

static void test_smoothing(void)
{
    NeoMinkDisplay *display = neomink_open("Smoothing test", 32, 24, false);
    assert(display);
    SDL_Window **windows = SDL_GetWindows(NULL);
    assert(windows && windows[0]);
    SDL_Renderer *renderer = SDL_GetRenderer(windows[0]);
    SDL_free(windows);
    assert(renderer);
    const Uint8 direct = render_edge(display, renderer, false);
    const Uint8 smooth = render_edge(display, renderer, true);
    SDL_Log("Subpixel edge coverage: direct=%u smooth=%u", direct, smooth);
    assert(direct == 0 || direct == 255);
    assert(smooth >= 100 && smooth <= 155);
    assert(render_edge(display, renderer, false) == direct);
    neomink_close(display);
}

int main(int argc, char **argv)
{
    const bool launcher_only = argc == 2 && SDL_strcmp(argv[1], "--launcher-only") == 0;
    char *path = NULL;
    const char *icon = "packaging/linux/neomink-app-008-128.png";
    assert(SDL_Init(SDL_INIT_EVENTS));
    assert(SDL_AddEventWatch(watch_window, &path));
    const int opened = neomink_home(&path, "0.0.33 Pre-Alpha", icon, NULL, 0);
    if (opened < 0) SDL_Log("Could not open the launcher: %s", neomink_error());
    assert(opened == 1);
    assert(path && SDL_strcmp(path, "/tmp/NeoMink example/main.mink") == 0);
    neomink_free_path(path);

    assert(SDL_Init(SDL_INIT_EVENTS));
    assert(SDL_AddEventWatch(watch_window, NULL));
    assert(neomink_home(&path, "0.0.33 Pre-Alpha", icon, NULL, 0) == 0);
    assert(path == NULL);
    assert(SDL_Init(SDL_INIT_EVENTS));
    assert(SDL_AddEventWatch(watch_open, NULL));
    assert(neomink_home(&path, "0.0.33 Pre-Alpha", icon, NULL, 0) == 1);
    assert(path && SDL_strcmp(path, "::file") == 0);
    neomink_free_path(path);
    assert(SDL_Init(SDL_INIT_EVENTS));
    assert(SDL_AddEventWatch(watch_keyboard_open, NULL));
    assert(neomink_home(&path, "0.0.33 Pre-Alpha", icon, NULL, 0) == 1);
    assert(path && SDL_strcmp(path, "::file") == 0);
    neomink_free_path(path);
    const char *const recent[] = {"DPad Lab"};
    assert(SDL_Init(SDL_INIT_EVENTS));
    assert(SDL_AddEventWatch(watch_keyboard_open, &path));
    assert(neomink_home(&path, "0.0.33 Pre-Alpha", icon, recent, 1) == 1);
    assert(path && SDL_strcmp(path, "::recent:0") == 0);
    neomink_free_path(path);
    test_path_prompt();
    if (launcher_only) {
        test_home_logo(icon);
        return 0;
    }
    test_game_events();
    test_text_events();
    test_text_geometry();
    test_clipboard();
    test_texture_region();
    test_smoothing();
    test_mouse();
    test_gamepads();
    test_home_logo(icon);
    return 0;
}
