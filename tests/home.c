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
        simulated.drop.data = "/tmp/NeoFerret example/main.nfgame";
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
    assert(SDL_PushEvent(&keyboard));
    keyboard.type = SDL_EVENT_KEY_UP;
    keyboard.key.repeat = false;
    assert(SDL_PushEvent(&keyboard));
    focus.type = SDL_EVENT_WINDOW_FOCUS_LOST;
    assert(SDL_PushEvent(&focus));

    const char *key = NULL;
    assert(neoferret_next_event(display, &key) == NEOFERRET_FOCUS && !key);
    assert(neoferret_next_event(display, &key) == NEOFERRET_PRESS && SDL_strcmp(key, "right") == 0);
    assert(neoferret_next_event(display, &key) == NEOFERRET_IGNORED && !key);
    assert(neoferret_next_event(display, &key) == NEOFERRET_RELEASE && SDL_strcmp(key, "right") == 0);
    assert(neoferret_next_event(display, &key) == NEOFERRET_BLUR && !key);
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

int main(void)
{
    char *path = NULL;
    assert(SDL_Init(SDL_INIT_EVENTS));
    assert(SDL_AddEventWatch(watch_window, &path));
    assert(neoferret_home(&path) == 1);
    assert(path && SDL_strcmp(path, "/tmp/NeoFerret example/main.nfgame") == 0);
    neoferret_free_path(path);

    assert(SDL_Init(SDL_INIT_EVENTS));
    assert(SDL_AddEventWatch(watch_window, NULL));
    assert(neoferret_home(&path) == 0);
    assert(path == NULL);
    test_game_events();
    test_texture_region();
    return 0;
}
