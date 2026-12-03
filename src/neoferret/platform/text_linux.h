#ifndef NEOFERRET_TEXT_LINUX_H
#define NEOFERRET_TEXT_LINUX_H
#include <SDL3/SDL.h>

enum { NEOFERRET_TEXT_SLOTS = 32 };
typedef struct {
    SDL_Texture *texture;
    char *text;
    int pixels, width, height, left, top;
} NeoFerretTextEntry;
typedef struct {
    NeoFerretTextEntry entries[NEOFERRET_TEXT_SLOTS];
    unsigned int next;
} NeoFerretTextCache;

bool neoferret_label(SDL_Renderer *renderer, NeoFerretTextCache *cache,
                     const char *text, float x, float y, int pixels, SDL_Color color);
bool neoferret_text_cursor(const char *text, int pixels, int index, float *x);
bool neoferret_text_index(const char *text, int pixels, float x, int *index);
void neoferret_text_close(NeoFerretTextCache *cache);
#endif
