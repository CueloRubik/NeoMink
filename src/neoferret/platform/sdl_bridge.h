#ifndef NEOFERRET_SDL_BRIDGE_H
#define NEOFERRET_SDL_BRIDGE_H

#include <stdbool.h>

typedef struct NeoFerretDisplay NeoFerretDisplay;
NeoFerretDisplay *neoferret_open(const char *title, int width, int height);
void neoferret_close(NeoFerretDisplay *display);
const char *neoferret_error(void);
bool neoferret_notice(const char *message, bool error);
int neoferret_confirm(const char *message);
int neoferret_home(char **path);
void neoferret_free_path(char *path);
enum NeoFerretEvent { NEOFERRET_NONE, NEOFERRET_IGNORED, NEOFERRET_CLOSE, NEOFERRET_FOCUS, NEOFERRET_BLUR, NEOFERRET_PRESS, NEOFERRET_RELEASE, NEOFERRET_ENTERED_TEXT, NEOFERRET_EDITING_TEXT, NEOFERRET_REPEAT };
int neoferret_next_event(NeoFerretDisplay *display, const char **value);
bool neoferret_text_input(NeoFerretDisplay *display, bool enabled);
bool neoferret_text_input_area(NeoFerretDisplay *display, int x, int y, int w, int h, int cursor);
unsigned int neoferret_modifiers(NeoFerretDisplay *display);
bool neoferret_clip(NeoFerretDisplay *display, int x, int y, int w, int h);
bool neoferret_unclip(NeoFerretDisplay *display);
bool neoferret_cursor_x(const char *text, int scale, int index, float *x);
bool neoferret_index_at(const char *text, int scale, float x, int *index);
bool neoferret_focused(NeoFerretDisplay *display);
void neoferret_begin_input(NeoFerretDisplay *display);
bool neoferret_pointer(NeoFerretDisplay *display, float *x, float *y);
unsigned int neoferret_mouse_buttons(NeoFerretDisplay *display, int state);
bool neoferret_color(NeoFerretDisplay *display, int r, int g, int b, int a);
bool neoferret_clear(NeoFerretDisplay *display);
bool neoferret_fill(NeoFerretDisplay *display, float x, float y, float w, float h);
typedef struct SDL_Texture SDL_Texture;
SDL_Texture *neoferret_texture(NeoFerretDisplay *display, int w, int h, void *rgb);
void neoferret_texture_destroy(SDL_Texture *texture);
bool neoferret_texture_draw(NeoFerretDisplay *display, SDL_Texture *texture, const float *source, float x, float y, float w, float h);
bool neoferret_text(NeoFerretDisplay *display, const char *text, float x, float y, int scale);
bool neoferret_present(NeoFerretDisplay *display);

#endif
