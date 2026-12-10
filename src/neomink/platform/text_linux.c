#include "text_linux.h"
#include <fontconfig/fontconfig.h>

/* Minimal bindings to the stable Linux Cairo and PangoCairo C ABIs.
   Opaque objects stay in their libraries; all coordinates are logical pixels. */
typedef struct _cairo_surface cairo_surface_t;
typedef struct _cairo cairo_t;
typedef struct _PangoLayout PangoLayout;
typedef struct _PangoFontDescription PangoFontDescription;
typedef struct { int x, y, width, height; } PangoRectangle;
extern cairo_surface_t *cairo_image_surface_create(int format, int width, int height);
extern int cairo_surface_status(cairo_surface_t *surface);
extern void cairo_surface_destroy(cairo_surface_t *surface);
extern void cairo_surface_flush(cairo_surface_t *surface);
extern unsigned char *cairo_image_surface_get_data(cairo_surface_t *surface);
extern int cairo_image_surface_get_stride(cairo_surface_t *surface);
extern cairo_t *cairo_create(cairo_surface_t *surface);
extern void cairo_destroy(cairo_t *context);
extern int cairo_status(cairo_t *context);
extern void cairo_move_to(cairo_t *context, double x, double y);
extern void cairo_set_source_rgba(cairo_t *context, double r, double g, double b, double a);
extern PangoLayout *pango_cairo_create_layout(cairo_t *context);
extern void pango_cairo_update_layout(cairo_t *context, PangoLayout *layout);
extern void pango_cairo_show_layout(cairo_t *context, PangoLayout *layout);
extern PangoFontDescription *pango_font_description_from_string(const char *desc);
extern void pango_font_description_set_absolute_size(PangoFontDescription *desc, double size);
extern void pango_font_description_free(PangoFontDescription *desc);
extern void pango_layout_set_font_description(PangoLayout *layout, const PangoFontDescription *desc);
extern void pango_layout_set_text(PangoLayout *layout, const char *text, int length);
extern void pango_layout_set_single_paragraph_mode(PangoLayout *layout, int enabled);
extern void pango_layout_get_pixel_extents(PangoLayout *layout, PangoRectangle *ink, PangoRectangle *logical);
extern void pango_layout_get_cursor_pos(PangoLayout *layout, int index,
                                        PangoRectangle *strong, PangoRectangle *weak);
extern int pango_layout_xy_to_index(PangoLayout *layout, int x, int y,
                                   int *index, int *trailing);
extern void g_object_unref(void *object);

enum { CAIRO_A8 = 2, PANGO_DEVICE_SCALE = 1024 };

bool neomink_register_font(const char *path)
{
    return FcConfigAppFontAddFile(NULL, (const FcChar8 *)path);
}

static void release_entry(NeoMinkTextEntry *entry)
{
    if (entry->texture) SDL_DestroyTexture(entry->texture);
    SDL_free(entry->text);
    *entry = (NeoMinkTextEntry){0};
}

void neomink_text_close(NeoMinkTextCache *cache)
{
    for (int i = 0; i < NEOMINK_TEXT_SLOTS; ++i) release_entry(&cache->entries[i]);
}

static PangoLayout *new_layout(cairo_t *context, const char *text, int pixels, bool monospace)
{
    if (cairo_status(context) != 0) return NULL;
    PangoLayout *layout = pango_cairo_create_layout(context);
    if (!layout) return NULL;
    PangoFontDescription *font = pango_font_description_from_string(monospace ? "Monospace" : "Sans");
    if (!font) {
        g_object_unref(layout);
        return NULL;
    }
    pango_font_description_set_absolute_size(font, (double)pixels * PANGO_DEVICE_SCALE);
    pango_layout_set_font_description(layout, font);
    pango_font_description_free(font);
    pango_layout_set_single_paragraph_mode(layout, 1);
    pango_layout_set_text(layout, text, -1);
    return layout;
}

static PangoLayout *measure_layout(const char *text, int pixels, bool monospace)
{
    cairo_surface_t *surface = cairo_image_surface_create(CAIRO_A8, 1, 1);
    cairo_t *context = cairo_create(surface);
    PangoLayout *layout = new_layout(context, text, pixels, monospace);
    cairo_destroy(context);
    cairo_surface_destroy(surface);
    if (!layout) SDL_SetError("Could not measure text");
    return layout;
}

static bool text_cursor(const char *text, int pixels, int index, float *x, bool monospace)
{
    PangoLayout *layout = measure_layout(text, pixels, monospace);
    if (!layout) return false;
    PangoRectangle caret;
    pango_layout_get_cursor_pos(layout, index, &caret, NULL);
    *x = (float)caret.x / PANGO_DEVICE_SCALE;
    g_object_unref(layout);
    return true;
}

bool neomink_text_cursor(const char *text, int pixels, int index, float *x)
{
    return text_cursor(text, pixels, index, x, false);
}

bool neomink_code_cursor(const char *text, int pixels, int index, float *x)
{
    return text_cursor(text, pixels, index, x, true);
}

bool neomink_text_index(const char *text, int pixels, float x, int *index)
{
    PangoLayout *layout = measure_layout(text, pixels, false);
    if (!layout) return false;
    int byte, trailing;
    pango_layout_xy_to_index(layout, (int)(x * PANGO_DEVICE_SCALE), 0, &byte, &trailing);
    const char *caret = text + byte;
    while (trailing-- > 0 && *caret) {
        ++caret;
        while (((unsigned char)*caret & 0xC0) == 0x80) ++caret;
    }
    *index = (int)(caret - text);
    g_object_unref(layout);
    return true;
}

static bool make_entry(SDL_Renderer *renderer, NeoMinkTextEntry *entry,
                       const char *text, int pixels, bool monospace)
{
    cairo_surface_t *probe = cairo_image_surface_create(CAIRO_A8, 1, 1);
    cairo_t *probe_context = cairo_create(probe);
    cairo_surface_t *mask = NULL;
    cairo_t *context = NULL;
    PangoLayout *layout = NULL;
    SDL_Surface *rgba = NULL;
    bool success = false;
    layout = new_layout(probe_context, text, pixels, monospace);
    if (!layout) goto done;
    PangoRectangle ink, logical;
    pango_layout_get_pixel_extents(layout, &ink, &logical);
    entry->left = SDL_min(0, ink.x);
    entry->top = SDL_min(0, ink.y);
    entry->width = SDL_max(logical.width, ink.x + ink.width) - entry->left;
    entry->height = SDL_max(logical.height, ink.y + ink.height) - entry->top;
    if (entry->width < 1 || entry->width > 4096 || entry->height < 1 || entry->height > 256)
        goto done;
    mask = cairo_image_surface_create(CAIRO_A8, entry->width, entry->height);
    if (cairo_surface_status(mask) != 0) goto done;
    context = cairo_create(mask);
    cairo_move_to(context, -entry->left, -entry->top);
    cairo_set_source_rgba(context, 1, 1, 1, 1);
    pango_cairo_update_layout(context, layout);
    pango_cairo_show_layout(context, layout);
    if (cairo_status(context) != 0) goto done;
    cairo_surface_flush(mask);
    const unsigned char *coverage = cairo_image_surface_get_data(mask);
    if (!coverage) goto done;
    const int stride = cairo_image_surface_get_stride(mask);
    rgba = SDL_CreateSurface(entry->width, entry->height, SDL_PIXELFORMAT_RGBA32);
    if (!rgba) goto done;
    for (int y = 0; y < entry->height; ++y) {
        unsigned char *row = (unsigned char *)rgba->pixels + y * rgba->pitch;
        for (int x = 0; x < entry->width; ++x) {
            row[x * 4] = row[x * 4 + 1] = row[x * 4 + 2] = 255;
            row[x * 4 + 3] = coverage[y * stride + x];
        }
    }
    entry->texture = SDL_CreateTextureFromSurface(renderer, rgba);
    entry->text = SDL_strdup(text);
    entry->pixels = pixels;
    entry->monospace = monospace;
    success = entry->texture && entry->text && SDL_SetTextureBlendMode(entry->texture, SDL_BLENDMODE_BLEND);
done:
    if (rgba) SDL_DestroySurface(rgba);
    if (context) cairo_destroy(context);
    if (mask) cairo_surface_destroy(mask);
    if (layout) g_object_unref(layout);
    cairo_destroy(probe_context);
    cairo_surface_destroy(probe);
    if (!success) {
        release_entry(entry);
        return SDL_SetError("Could not render the Unicode label");
    }
    return true;
}

static bool draw_label(SDL_Renderer *renderer, NeoMinkTextCache *cache, const char *text,
                       float x, float y, int pixels, SDL_Color color, bool monospace)
{
    if (!*text) return true;
    NeoMinkTextEntry *entry = NULL;
    for (int i = 0; i < NEOMINK_TEXT_SLOTS; ++i) {
        NeoMinkTextEntry *candidate = &cache->entries[i];
        if (candidate->text && candidate->pixels == pixels &&
            candidate->monospace == monospace && SDL_strcmp(candidate->text, text) == 0) {
            entry = candidate;
            break;
        }
    }
    if (!entry) {
        entry = &cache->entries[cache->next++ % NEOMINK_TEXT_SLOTS];
        release_entry(entry);
        if (!make_entry(renderer, entry, text, pixels, monospace)) return false;
    }
    const SDL_FRect dst = {x + entry->left, y + entry->top, entry->width, entry->height};
    return SDL_SetTextureColorMod(entry->texture, color.r, color.g, color.b) &&
           SDL_SetTextureAlphaMod(entry->texture, color.a) &&
           SDL_RenderTexture(renderer, entry->texture, NULL, &dst);
}

bool neomink_label(SDL_Renderer *renderer, NeoMinkTextCache *cache,
                   const char *text, float x, float y, int pixels, SDL_Color color)
{
    return draw_label(renderer, cache, text, x, y, pixels, color, false);
}

bool neomink_label_monospace(SDL_Renderer *renderer, NeoMinkTextCache *cache,
                            const char *text, float x, float y, int pixels, SDL_Color color)
{
    return draw_label(renderer, cache, text, x, y, pixels, color, true);
}
