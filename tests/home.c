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
    return 0;
}
