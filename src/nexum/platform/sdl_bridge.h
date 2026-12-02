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
enum NxEvent { NX_NONE, NX_IGNORED, NX_CLOSE, NX_FOCUS, NX_BLUR, NX_PRESS, NX_RELEASE };
int nx_next_event(NxDisplay *display, const char **key);
bool nx_focused(NxDisplay *display);
bool nx_color(NxDisplay *display, int r, int g, int b, int a);
bool nx_clear(NxDisplay *display);
bool nx_fill(NxDisplay *display, float x, float y, float w, float h);
bool nx_present(NxDisplay *display);

#endif
