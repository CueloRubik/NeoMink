#include <SDL3/SDL.h>

typedef struct {
    SDL_AtomicInt ready;
    char *path;
    int status;
} FileSelection;

static void SDLCALL selected(void *userdata, const char *const *files, int filter)
{
    FileSelection *result = userdata;
    (void)filter;
    result->status = -1;
    if (files) {
        if (!files[0]) {
            result->status = 0;
        } else {
            result->path = SDL_strdup(files[0]);
            if (result->path) result->status = 1;
        }
    }
    SDL_SetAtomicInt(&result->ready, 1);
}

int neomink_portal_path(int mode, char **path)
{
    *path = NULL;
    if (!SDL_InitSubSystem(SDL_INIT_VIDEO)) return -1;
    FileSelection selection = { .status = -1 };
    const char *hint = SDL_GetHint(SDL_HINT_FILE_DIALOG_DRIVER);
    char *previous = hint ? SDL_strdup(hint) : NULL;
    if ((hint && !previous) ||
        !SDL_SetHintWithPriority(SDL_HINT_FILE_DIALOG_DRIVER, "portal", SDL_HINT_OVERRIDE)) {
        SDL_free(previous);
        SDL_QuitSubSystem(SDL_INIT_VIDEO);
        return -1;
    }
    static const SDL_DialogFileFilter text[] = {{"Text files", "txt;md"}, {"All files", "*"}};
    static const SDL_DialogFileFilter packages[] = {
        {"NeoMink packages and Nim files", "mink;nfapp;nfp;nfgame;nim"}, {"All files", "*"}
    };
    static const SDL_DialogFileFilter archives[] = {{"Portable NeoMink ZIP", "zip"}};
    static const SDL_DialogFileFilter sources[] = {{"Nim source files", "nim"}};
    SDL_Window *parent = SDL_GetKeyboardFocus();
    switch (mode) {
    case 1: SDL_ShowOpenFolderDialog(selected, &selection, parent, NULL, false); break;
    case 2: SDL_ShowOpenFileDialog(selected, &selection, parent, text, SDL_arraysize(text), NULL, false); break;
    case 3: SDL_ShowSaveFileDialog(selected, &selection, parent, text, SDL_arraysize(text), NULL); break;
    case 4: SDL_ShowOpenFileDialog(selected, &selection, parent, sources, SDL_arraysize(sources), NULL, false); break;
    case 5: SDL_ShowSaveFileDialog(selected, &selection, parent, archives, SDL_arraysize(archives), NULL); break;
    case 6: SDL_ShowOpenFileDialog(selected, &selection, parent, NULL, 0, NULL, false); break;
    default:
        SDL_ShowOpenFileDialog(selected, &selection, parent, packages, SDL_arraysize(packages), NULL, false);
        break;
    }
    while (SDL_GetAtomicInt(&selection.ready) == 0) {
        SDL_PumpEvents();
        SDL_Delay(15);
    }
    if (previous) {
        SDL_SetHintWithPriority(SDL_HINT_FILE_DIALOG_DRIVER, previous, SDL_HINT_OVERRIDE);
        SDL_free(previous);
    } else {
        SDL_ResetHint(SDL_HINT_FILE_DIALOG_DRIVER);
    }
    SDL_QuitSubSystem(SDL_INIT_VIDEO);
    *path = selection.path;
    return selection.status;
}
