#ifndef NEOMINK_TEXT_LINUX_H
#define NEOMINK_TEXT_LINUX_H
#include <SDL3/SDL.h>

typedef struct NeoMinkFont NeoMinkFont;

enum { NEOMINK_TEXT_SLOTS = 128 };
typedef struct {
    SDL_Texture *texture;
    char *text;
    int pixels, width, height, left, top, variant, raster;
    unsigned int bytes;
    bool monospace;
    NeoMinkFont *face;
} NeoMinkTextEntry;
typedef struct {
    NeoMinkTextEntry entries[NEOMINK_TEXT_SLOTS];
    unsigned int next, bytes;
    int raster_scale;
} NeoMinkTextCache;

bool neomink_label(SDL_Renderer *renderer, NeoMinkTextCache *cache,
                     const char *text, float x, float y, int pixels, SDL_Color color);
bool neomink_label_monospace(SDL_Renderer *renderer, NeoMinkTextCache *cache,
                            const char *text, float x, float y, int pixels, SDL_Color color);
bool neomink_text_cursor(const char *text, int pixels, int index, float *x);
void neomink_code_font(int variant);
bool neomink_code_cursor(const char *text, int pixels, int index, float *x);
bool neomink_text_index(const char *text, int pixels, float x, int *index);
bool neomink_register_font(const char *path);
NeoMinkFont *neomink_load_font(const char *path, const char *fallback);
void neomink_free_font(NeoMinkFont *face);
bool neomink_font_width(NeoMinkFont *face, const char *text, int pixels, float *width);
bool neomink_label_font(SDL_Renderer *renderer, NeoMinkTextCache *cache, NeoMinkFont *face,
                       const char *text, float x, float y, int pixels, SDL_Color color);
void neomink_forget_font(NeoMinkTextCache *cache, NeoMinkFont *face);
void neomink_text_close(NeoMinkTextCache *cache);
#endif
