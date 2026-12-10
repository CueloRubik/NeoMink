#ifndef NEOMINK_SDL_BRIDGE_H
#define NEOMINK_SDL_BRIDGE_H

#include <stdbool.h>

typedef struct NeoMinkDisplay NeoMinkDisplay;
typedef struct NeoMinkFont NeoMinkFont;
NeoMinkDisplay *neomink_open(const char *title, int width, int height, bool resizable);
bool neomink_workspace_size(NeoMinkDisplay *display, int *width, int *height);
void neomink_set_smoothing(NeoMinkDisplay *display, bool enabled);
bool neomink_smoothing_active(NeoMinkDisplay *display);
bool neomink_begin_frame(NeoMinkDisplay *display);
bool neomink_resolve_frame(NeoMinkDisplay *display);
bool neomink_circle(NeoMinkDisplay *display, float x, float y, float radius, int r, int g, int b, int a);
bool neomink_ui_text(NeoMinkDisplay *display, const char *text, float x, float y, int pixels);
void neomink_maximize(NeoMinkDisplay *display);
void neomink_set_window_icon(NeoMinkDisplay *display, const char *path);
void neomink_close(NeoMinkDisplay *display);
const char *neomink_error(void);
bool neomink_notice(const char *message, bool error);
int neomink_confirm(const char *message, const char *action);
int neomink_home(char **path, const char *version, const char *icon, const char *const *recent, int count);
int neomink_template_prompt(const char *const *labels, int count);
int neomink_path_prompt(char **selected, const char *title, const char *hint);
int neomink_text_prompt(char **selected, const char *title, const char *hint, bool allow_empty);
void neomink_free_path(char *path);
enum NeoMinkEvent { NEOMINK_NONE, NEOMINK_IGNORED, NEOMINK_CLOSE, NEOMINK_FOCUS, NEOMINK_BLUR, NEOMINK_PRESS, NEOMINK_RELEASE, NEOMINK_ENTERED_TEXT, NEOMINK_EDITING_TEXT, NEOMINK_REPEAT, NEOMINK_DROP_FILE };
void neomink_enable_project_drop(NeoMinkDisplay *display);
int neomink_next_event(NeoMinkDisplay *display, const char **value);
bool neomink_text_input(NeoMinkDisplay *display, bool enabled);
bool neomink_text_input_area(NeoMinkDisplay *display, int x, int y, int w, int h, int cursor);
unsigned int neomink_modifiers(NeoMinkDisplay *display);
bool neomink_clip(NeoMinkDisplay *display, int x, int y, int w, int h);
bool neomink_unclip(NeoMinkDisplay *display);
bool neomink_cursor_x(const char *text, int scale, int index, float *x);
bool neomink_index_at(const char *text, int scale, float x, int *index);
char *neomink_clipboard_text(void);
bool neomink_set_clipboard_text(const char *text);
bool neomink_focused(NeoMinkDisplay *display);
float neomink_wheel_x(NeoMinkDisplay *display);
float neomink_wheel_y(NeoMinkDisplay *display);
void neomink_begin_input(NeoMinkDisplay *display);
bool neomink_pointer(NeoMinkDisplay *display, float *x, float *y);
unsigned int neomink_mouse_buttons(NeoMinkDisplay *display, int state);
bool neomink_color(NeoMinkDisplay *display, int r, int g, int b, int a);
bool neomink_clear(NeoMinkDisplay *display);
bool neomink_fill(NeoMinkDisplay *display, float x, float y, float w, float h);
bool neomink_stroke(NeoMinkDisplay *display, float x, float y, float x2, float y2,
                     float width, int r, int g, int b, int a);
typedef struct SDL_Texture SDL_Texture;
SDL_Texture *neomink_texture(NeoMinkDisplay *display, int w, int h, void *rgb);
SDL_Texture *neomink_texture_rgba(NeoMinkDisplay *display, int w, int h, void *rgba);
bool neomink_texture_filter(SDL_Texture *texture, bool linear);
void neomink_texture_destroy(SDL_Texture *texture);
bool neomink_texture_draw(NeoMinkDisplay *display, SDL_Texture *texture, const float *source, float x, float y, float w, float h);
bool neomink_text(NeoMinkDisplay *display, const char *text, float x, float y, int scale);
bool neomink_code_text(NeoMinkDisplay *display, const char *text, float x, float y, int pixels);
bool neomink_font_text(NeoMinkDisplay *display, NeoMinkFont *face,
                        const char *text, float x, float y, int pixels);
void neomink_display_free_font(NeoMinkDisplay *display, NeoMinkFont *face);
bool neomink_present(NeoMinkDisplay *display);

#endif
