#ifndef NEXUM_SDL_BRIDGE_H
#define NEXUM_SDL_BRIDGE_H

#include <stdbool.h>

typedef struct NxDisplay NxDisplay;
NxDisplay *nx_open(const char *title, int width, int height);
void nx_close(NxDisplay *display);
const char *nx_error(void);
bool nx_notice(const char *message, bool error);
int nx_confirm(const char *message);
int nx_home(char **path);
void nx_free_path(char *path);
bool nx_poll_close(NxDisplay *display);
bool nx_key_down(NxDisplay *display, const char *name);
bool nx_color(NxDisplay *display, int r, int g, int b, int a);
bool nx_clear(NxDisplay *display);
bool nx_fill(NxDisplay *display, float x, float y, float w, float h);
bool nx_present(NxDisplay *display);

#endif
