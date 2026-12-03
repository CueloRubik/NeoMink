#include <assert.h>
#include <SDL3/SDL.h>
#include "sdl_bridge.h"

static bool watch_window(void *action, SDL_Event *event)
{
    if (event->type != SDL_EVENT_WINDOW_SHOWN) return true;
    SDL_Event simulated = {0};
    if (action) {
        simulated.type = SDL_EVENT_DROP_FILE;
        simulated.drop.windowID = event->window.windowID;
        simulated.drop.data = "/tmp/NeoFerret example/main.nfapp";
    } else {
        simulated.type = SDL_EVENT_WINDOW_CLOSE_REQUESTED;
        simulated.window.windowID = event->window.windowID;
    }
    assert(SDL_PushEvent(&simulated));
    return true;
}

static void test_game_events(void)
{
    NeoFerretDisplay *display = neoferret_open("Input test", 320, 240);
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
    assert(neoferret_next_event(display, &key) == NEOFERRET_FOCUS && !key);
    assert(neoferret_next_event(display, &key) == NEOFERRET_PRESS && SDL_strcmp(key, "right") == 0);
    assert(neoferret_next_event(display, &key) == NEOFERRET_REPEAT && SDL_strcmp(key, "right") == 0);
    assert(neoferret_modifiers(display) == 3);
    assert(neoferret_next_event(display, &key) == NEOFERRET_RELEASE && SDL_strcmp(key, "right") == 0);
    assert(neoferret_next_event(display, &key) == NEOFERRET_BLUR && !key);
    assert(neoferret_modifiers(display) == 0);
    neoferret_close(display);
}
static void test_text_events(void)
{
    NeoFerretDisplay *display = neoferret_open("Text input test", 320, 240);
    assert(display);
    SDL_Window **windows = SDL_GetWindows(NULL);
    SDL_Window *window = windows[0];
    SDL_free(windows);
    SDL_WindowID id = SDL_GetWindowID(window);

    assert(!SDL_TextInputActive(window));
    assert(neoferret_text_input(display, true));
    assert(SDL_TextInputActive(window));
    assert(neoferret_text_input_area(display, 30, 40, 150, 28, 14));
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
    assert(neoferret_next_event(display, &value) == NEOFERRET_FOCUS);
    assert(neoferret_next_event(display, &value) == NEOFERRET_EDITING_TEXT && SDL_strcmp(value, "é") == 0);
    assert(neoferret_next_event(display, &value) == NEOFERRET_ENTERED_TEXT && SDL_strcmp(value, "café") == 0);
    assert(neoferret_next_event(display, &value) == NEOFERRET_BLUR);
    assert(neoferret_next_event(display, &value) == NEOFERRET_IGNORED && !value);
    assert(neoferret_next_event(display, &value) == NEOFERRET_FOCUS);
    assert(neoferret_text_input(display, false));
    assert(!SDL_TextInputActive(window));
    assert(neoferret_next_event(display, &value) == NEOFERRET_IGNORED && !value);
    neoferret_close(display);
}

static void test_text_geometry(void)
{
    NeoFerretDisplay *display = neoferret_open("Text geometry test", 96, 48);
    assert(display);
    float start, middle, end;
    int index;
    assert(neoferret_cursor_x("éx", 1, 0, &start));
    assert(neoferret_cursor_x("éx", 1, 2, &middle));
    assert(neoferret_cursor_x("éx", 1, 3, &end));
    assert(start == 0 && middle > start && end > middle);
    assert(neoferret_index_at("éx", 1, middle, &index) && index == 2);
    assert(neoferret_index_at("éx", 1, -10, &index) && index == 0);
    assert(neoferret_index_at("éx", 1, end + 10, &index) && index == 3);
    assert(neoferret_index_at("", 1, 0, &index) && index == 0);

    assert(neoferret_color(display, 0, 0, 0, 255));
    assert(neoferret_clear(display));
    assert(neoferret_clip(display, 20, 10, 30, 20));
    assert(neoferret_color(display, 200, 20, 20, 255));
    assert(neoferret_fill(display, 0, 0, 96, 48));
    assert(neoferret_unclip(display));
    assert(neoferret_color(display, 20, 200, 20, 255));
    assert(neoferret_fill(display, 0, 0, 10, 10));
    SDL_Window **windows = SDL_GetWindows(NULL);
    SDL_Surface *pixels = SDL_RenderReadPixels(SDL_GetRenderer(windows[0]), NULL);
    SDL_free(windows);
    Uint8 r, g, b, a;
    assert(pixels && SDL_ReadSurfacePixel(pixels, 5, 5, &r, &g, &b, &a) && g == 200);
    assert(SDL_ReadSurfacePixel(pixels, 25, 15, &r, &g, &b, &a) && r == 200);
    assert(SDL_ReadSurfacePixel(pixels, 60, 15, &r, &g, &b, &a) && r == 0 && g == 0);
    SDL_DestroySurface(pixels);
    neoferret_close(display);
}

static void test_texture_region(void)
{
    NeoFerretDisplay *display = neoferret_open("Atlas test", 32, 32);
    assert(display);
    Uint8 rgb[] = {255, 0, 0, 0, 255, 0};
    SDL_Texture *texture = neoferret_texture(display, 2, 1, rgb);
    assert(texture);
    const float region[] = {1, 0, 1, 1};
    assert(neoferret_color(display, 0, 0, 0, 255));
    assert(neoferret_clear(display));
    assert(neoferret_texture_draw(display, texture, region, 0, 0, 16, 16));

    int count = 0;
    SDL_Window **windows = SDL_GetWindows(&count);
    assert(count == 1);
    SDL_Surface *pixels = SDL_RenderReadPixels(SDL_GetRenderer(windows[0]), NULL);
    assert(pixels);
    Uint8 r, g, b, a;
    assert(SDL_ReadSurfacePixel(pixels, 8, 8, &r, &g, &b, &a));
    assert(r == 0 && g == 255 && b == 0 && a == 255);
    assert(SDL_ReadSurfacePixel(pixels, 20, 20, &r, &g, &b, &a));
    assert(r == 0 && g == 0 && b == 0 && a == 255);
    SDL_DestroySurface(pixels);
    SDL_free(windows);
    neoferret_texture_destroy(texture);
    neoferret_close(display);
}

static void test_mouse(void)
{
    NeoFerretDisplay *display = neoferret_open("Mouse test", 320, 240);
    assert(display);
    int count = 0;
    SDL_Window **windows = SDL_GetWindows(&count);
    assert(count == 1);
    SDL_Window *window = windows[0];
    SDL_WindowID id = SDL_GetWindowID(window);
    SDL_free(windows);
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
    neoferret_begin_input(display);
    assert(neoferret_next_event(display, &key) == NEOFERRET_FOCUS);
    assert(neoferret_next_event(display, &key) == NEOFERRET_IGNORED);
    float x, y;
    assert(neoferret_pointer(display, &x, &y));
    assert(x > 159.5f && x < 160.5f && y > 89.5f && y < 90.5f);
    assert(neoferret_next_event(display, &key) == NEOFERRET_IGNORED);
    assert(neoferret_mouse_buttons(display, 0) == SDL_BUTTON_LMASK);
    assert(neoferret_mouse_buttons(display, 1) == SDL_BUTTON_LMASK);
    assert(neoferret_mouse_buttons(display, 2) == 0);
    assert(neoferret_next_event(display, &key) == NEOFERRET_NONE);

    neoferret_begin_input(display);
    assert(neoferret_mouse_buttons(display, 1) == 0);
    assert(neoferret_mouse_buttons(display, 0) == SDL_BUTTON_LMASK);
    motion.motion.x = 20.0f;
    assert(SDL_PushEvent(&motion));
    assert(neoferret_next_event(display, &key) == NEOFERRET_IGNORED);
    assert(!neoferret_pointer(display, &x, &y) && x == -1.0f && y == -1.0f);
    assert(neoferret_mouse_buttons(display, 0) == 0);
    assert(neoferret_mouse_buttons(display, 2) == SDL_BUTTON_LMASK);
    assert(neoferret_next_event(display, &key) == NEOFERRET_NONE);

    neoferret_begin_input(display);
    assert(SDL_PushEvent(&button));
    button.type = SDL_EVENT_MOUSE_BUTTON_UP;
    assert(SDL_PushEvent(&button));
    assert(neoferret_next_event(display, &key) == NEOFERRET_IGNORED);
    assert(neoferret_next_event(display, &key) == NEOFERRET_IGNORED);
    assert(neoferret_mouse_buttons(display, 1) == SDL_BUTTON_LMASK);
    assert(neoferret_mouse_buttons(display, 2) == SDL_BUTTON_LMASK);
    assert(neoferret_mouse_buttons(display, 0) == 0);
    assert(neoferret_next_event(display, &key) == NEOFERRET_NONE);

    neoferret_begin_input(display);
    button.type = SDL_EVENT_MOUSE_BUTTON_DOWN;
    button.button.button = SDL_BUTTON_RIGHT;
    focus.type = SDL_EVENT_WINDOW_FOCUS_LOST;
    assert(SDL_PushEvent(&button));
    assert(SDL_PushEvent(&focus));
    assert(neoferret_next_event(display, &key) == NEOFERRET_IGNORED);
    assert(neoferret_next_event(display, &key) == NEOFERRET_BLUR);
    assert(!neoferret_pointer(display, &x, &y));
    assert(neoferret_mouse_buttons(display, 0) == 0);
    assert(neoferret_mouse_buttons(display, 2) == SDL_BUTTON_RMASK);
    neoferret_close(display);
}

static bool watch_keyboard_open(void *context, SDL_Event *event)
{
    (void)context;
    if (event->type == SDL_EVENT_WINDOW_SHOWN) {
        SDL_Event key = {.type = SDL_EVENT_KEY_DOWN};
        key.key.windowID = event->window.windowID;
        key.key.scancode = SDL_SCANCODE_TAB;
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
        click.button.x = 100;
        click.button.y = 216;
        assert(SDL_PushEvent(&click));
    }
    return true;
}

int main(void)
{
    char *path = NULL;
    assert(SDL_Init(SDL_INIT_EVENTS));
    assert(SDL_AddEventWatch(watch_window, &path));
    assert(neoferret_home(&path) == 1);
    assert(path && SDL_strcmp(path, "/tmp/NeoFerret example/main.nfapp") == 0);
    neoferret_free_path(path);

    assert(SDL_Init(SDL_INIT_EVENTS));
    assert(SDL_AddEventWatch(watch_window, NULL));
    assert(neoferret_home(&path) == 0);
    assert(path == NULL);
    assert(SDL_Init(SDL_INIT_EVENTS));
    assert(SDL_AddEventWatch(watch_open, NULL));
    assert(neoferret_home(&path) == 1);
    assert(path && SDL_strcmp(path, "::file") == 0);
    neoferret_free_path(path);
    assert(SDL_Init(SDL_INIT_EVENTS));
    assert(SDL_AddEventWatch(watch_keyboard_open, NULL));
    assert(neoferret_home(&path) == 1);
    assert(path && SDL_strcmp(path, "::folder") == 0);
    neoferret_free_path(path);
    test_game_events();
    test_text_events();
    test_text_geometry();
    test_texture_region();
    test_mouse();
    return 0;
}
