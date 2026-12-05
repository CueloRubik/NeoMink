#ifndef NEOMINK_HOME_LINUX_H
#define NEOMINK_HOME_LINUX_H

#include "text_linux.h"

enum { HOME_WIDTH = 1000, HOME_HEIGHT = 620, HOME_PRIMARY = 3, HOME_RECENT_MAX = 4 };

SDL_Texture *neomink_home_logo(SDL_Window *window, SDL_Renderer *renderer, const char *path);
bool neomink_draw_home(SDL_Renderer *renderer, NeoMinkTextCache *cache, SDL_Texture *logo,
                       const char *version,
                       const char *const *recent, int count, int focus, int hover, bool drop);
int neomink_home_hit(float x, float y, int count);

#endif
