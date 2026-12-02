#ifndef MINK_SDL_BRIDGE_H
#define MINK_SDL_BRIDGE_H

#include <stdbool.h>

typedef struct MinkDisplay MinkDisplay;
MinkDisplay *mink_open(const char *title, int width, int height);
void mink_close(MinkDisplay *display);
const char *mink_error(void);
bool mink_notice(const char *message, bool error);
int mink_confirm(const char *message);
int mink_home(char **path);
void mink_free_path(char *path);
enum MinkEvent { MINK_NONE, MINK_IGNORED, MINK_CLOSE, MINK_FOCUS, MINK_BLUR, MINK_PRESS, MINK_RELEASE };
int mink_next_event(MinkDisplay *display, const char **key);
bool mink_focused(MinkDisplay *display);
bool mink_color(MinkDisplay *display, int r, int g, int b, int a);
bool mink_clear(MinkDisplay *display);
bool mink_fill(MinkDisplay *display, float x, float y, float w, float h);
bool mink_present(MinkDisplay *display);

#endif
