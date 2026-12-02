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
        simulated.drop.data = "/tmp/Nexum example/main.nexum";
    } else {
        simulated.type = SDL_EVENT_WINDOW_CLOSE_REQUESTED;
        simulated.window.windowID = event->window.windowID;
    }
    assert(SDL_PushEvent(&simulated));
    return true;
}
int main(void)
{
    char *path = NULL;
    assert(SDL_Init(SDL_INIT_EVENTS));
    assert(SDL_AddEventWatch(watch_window, &path));
    assert(nx_home(&path) == 1);
    assert(path && SDL_strcmp(path, "/tmp/Nexum example/main.nexum") == 0);
    nx_free_path(path);

    assert(SDL_Init(SDL_INIT_EVENTS));
    assert(SDL_AddEventWatch(watch_window, NULL));
    assert(nx_home(&path) == 0);
    assert(path == NULL);
    return 0;
}
