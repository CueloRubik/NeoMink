#include "text_linux.h"
#include <fontconfig/fontconfig.h>

/* Minimal bindings to the stable Linux Cairo and PangoCairo C ABIs.
   Opaque objects stay in their libraries; all coordinates are logical pixels. */
typedef struct _cairo_surface cairo_surface_t;
typedef struct _cairo cairo_t;
typedef struct _PangoLayout PangoLayout;
typedef struct _PangoContext PangoContext;
typedef struct _PangoFontMap PangoFontMap;
typedef struct _PangoFontDescription PangoFontDescription;
typedef struct { int x, y, width, height; } PangoRectangle;
extern cairo_surface_t *cairo_image_surface_create(int format, int width, int height);
extern int cairo_surface_status(cairo_surface_t *surface);
extern void cairo_surface_destroy(cairo_surface_t *surface);
extern void cairo_surface_set_device_scale(cairo_surface_t *surface, double x_scale, double y_scale);
extern void cairo_surface_flush(cairo_surface_t *surface);
extern unsigned char *cairo_image_surface_get_data(cairo_surface_t *surface);
extern int cairo_image_surface_get_stride(cairo_surface_t *surface);
extern cairo_t *cairo_create(cairo_surface_t *surface);
extern void cairo_destroy(cairo_t *context);
extern int cairo_status(cairo_t *context);
extern void cairo_move_to(cairo_t *context, double x, double y);
extern void cairo_set_source_rgba(cairo_t *context, double r, double g, double b, double a);
extern PangoLayout *pango_cairo_create_layout(cairo_t *context);
extern PangoFontMap *pango_cairo_font_map_new_for_font_type(int font_type);
extern PangoContext *pango_font_map_create_context(PangoFontMap *fontmap);
extern void pango_fc_font_map_set_config(PangoFontMap *fontmap, FcConfig *config);
extern PangoLayout *pango_layout_new(PangoContext *context);
extern void pango_cairo_update_layout(cairo_t *context, PangoLayout *layout);
extern void pango_cairo_show_layout(cairo_t *context, PangoLayout *layout);
extern PangoFontDescription *pango_font_description_from_string(const char *desc);
extern void pango_font_description_set_family(PangoFontDescription *desc, const char *family);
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

enum { CAIRO_A8 = 2, CAIRO_FONT_TYPE_FT = 1, PANGO_DEVICE_SCALE = 1024 };

struct NeoMinkFont {
    PangoFontMap *map;
};

NeoMinkFont *neomink_load_font(const char *path, const char *fallback)
{
    FcConfig *config = FcInitLoadConfigAndFonts();
    if (!config) return NULL;
    NeoMinkFont *face = NULL;
    if (!FcConfigAppFontAddFile(config, (const FcChar8 *)path)) goto done;
    FcFontSet *fonts = FcConfigGetFonts(config, FcSetApplication);
    if (!fonts || fonts->nfont != 1) goto done;
    FcPattern *pattern = fonts->fonts[0];
    /* Keep this file distinguishable from a host font of the same family. */
    FcPatternDel(pattern, FC_FAMILY);
    if (!FcPatternAddString(pattern, FC_FAMILY, (const FcChar8 *)"MinkProjectFont")) goto done;
    /* Clean Ubuntu installations can rely entirely on the bundled fallback. */
    if (fallback && *fallback && !FcConfigAppFontAddFile(config, (const FcChar8 *)fallback))
        goto done;

    face = SDL_calloc(1, sizeof(*face));
    if (!face) goto done;
    face->map = pango_cairo_font_map_new_for_font_type(CAIRO_FONT_TYPE_FT);
    if (!face->map) {
        SDL_free(face);
        face = NULL;
        goto done;
    }
    pango_fc_font_map_set_config(face->map, config);
done:
    FcConfigDestroy(config);
    return face;
}

void neomink_free_font(NeoMinkFont *face)
{
    if (!face) return;
    g_object_unref(face->map);
    SDL_free(face);
}

bool neomink_register_font(const char *path)
{
    return FcConfigAppFontAddFile(NULL, (const FcChar8 *)path);
}

static void release_entry(NeoMinkTextCache *cache, NeoMinkTextEntry *entry)
{
    if (cache) cache->bytes -= entry->bytes;
    if (entry->texture) SDL_DestroyTexture(entry->texture);
    SDL_free(entry->text);
    *entry = (NeoMinkTextEntry){0};
}

void neomink_text_close(NeoMinkTextCache *cache)
{
    for (int i = 0; i < NEOMINK_TEXT_SLOTS; ++i) release_entry(cache, &cache->entries[i]);
}

static const char *code_families[] = {"Monospace", "DejaVu Sans Mono, Monospace",
                                      "Liberation Mono, Monospace"};
static int code_variant;

void neomink_code_font(int variant)
{
    if (variant >= 0 && variant < (int)SDL_arraysize(code_families)) code_variant = variant;
}

static PangoLayout *new_layout(cairo_t *context, const char *text, int pixels,
                              bool monospace, NeoMinkFont *face)
{
    if (cairo_status(context) != 0) return NULL;
    PangoLayout *layout;
    if (face) {
        PangoContext *font_context = pango_font_map_create_context(face->map);
        if (!font_context) return NULL;
        layout = pango_layout_new(font_context);
        g_object_unref(font_context);
    } else {
        layout = pango_cairo_create_layout(context);
    }
    if (!layout) return NULL;
    PangoFontDescription *font = pango_font_description_from_string(monospace ? "Monospace" : "Sans");
    if (!font) {
        g_object_unref(layout);
        return NULL;
    }
    if (face) pango_font_description_set_family(font, "MinkProjectFont, Sans");
    else if (monospace) pango_font_description_set_family(font, code_families[code_variant]);
    pango_font_description_set_absolute_size(font, (double)pixels * PANGO_DEVICE_SCALE);
    pango_layout_set_font_description(layout, font);
    pango_font_description_free(font);
    pango_layout_set_single_paragraph_mode(layout, 1);
    pango_layout_set_text(layout, text, -1);
    return layout;
}

static PangoLayout *measure_layout(const char *text, int pixels, bool monospace, NeoMinkFont *face)
{
    cairo_surface_t *surface = cairo_image_surface_create(CAIRO_A8, 1, 1);
    cairo_t *context = cairo_create(surface);
    PangoLayout *layout = new_layout(context, text, pixels, monospace, face);
    cairo_destroy(context);
    cairo_surface_destroy(surface);
    if (!layout) SDL_SetError("Could not measure text");
    return layout;
}

static bool text_cursor(const char *text, int pixels, int index, float *x, bool monospace)
{
    PangoLayout *layout = measure_layout(text, pixels, monospace, NULL);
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
    PangoLayout *layout = measure_layout(text, pixels, false, NULL);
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
                       const char *text, int pixels, bool monospace, NeoMinkFont *face, int requested_scale)
{
    cairo_surface_t *probe = cairo_image_surface_create(CAIRO_A8, 1, 1);
    cairo_t *probe_context = cairo_create(probe);
    cairo_surface_t *mask = NULL;
    cairo_t *context = NULL;
    PangoLayout *layout = NULL;
    SDL_Surface *rgba = NULL;
    bool success = false;
    layout = new_layout(probe_context, text, pixels, monospace, face);
    if (!layout) goto done;
    PangoRectangle ink, logical;
    pango_layout_get_pixel_extents(layout, &ink, &logical);
    entry->left = SDL_min(0, ink.x);
    entry->top = SDL_min(0, ink.y);
    entry->width = SDL_max(logical.width, ink.x + ink.width) - entry->left;
    entry->height = SDL_max(logical.height, ink.y + ink.height) - entry->top;
    if (entry->width < 1 || entry->width > 4096 || entry->height < 1 || entry->height > 256)
        goto done;
    const int scale = entry->width > 4096 / requested_scale ? 1 : requested_scale;
    const int raster_width = entry->width * scale, raster_height = entry->height * scale;
    mask = cairo_image_surface_create(CAIRO_A8, raster_width, raster_height);
    cairo_surface_set_device_scale(mask, scale, scale);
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
    rgba = SDL_CreateSurface(raster_width, raster_height, SDL_PIXELFORMAT_RGBA32);
    if (!rgba) goto done;
    for (int y = 0; y < raster_height; ++y) {
        unsigned char *row = (unsigned char *)rgba->pixels + y * rgba->pitch;
        for (int x = 0; x < raster_width; ++x) {
            row[x * 4] = row[x * 4 + 1] = row[x * 4 + 2] = 255;
            row[x * 4 + 3] = coverage[y * stride + x];
        }
    }
    entry->texture = SDL_CreateTextureFromSurface(renderer, rgba);
    entry->text = SDL_strdup(text);
    entry->pixels = pixels;
    entry->monospace = monospace;
    entry->variant = monospace ? code_variant : 0;
    entry->raster = requested_scale;
    entry->bytes = (unsigned int)(raster_width * raster_height * 4);
    entry->face = face;
    success = entry->texture && entry->text && SDL_SetTextureBlendMode(entry->texture, SDL_BLENDMODE_BLEND);
done:
    if (rgba) SDL_DestroySurface(rgba);
    if (context) cairo_destroy(context);
    if (mask) cairo_surface_destroy(mask);
    if (layout) g_object_unref(layout);
    cairo_destroy(probe_context);
    cairo_surface_destroy(probe);
    if (!success) {
        release_entry(NULL, entry);
        return SDL_SetError("Could not render the Unicode label");
    }
    return true;
}

static bool draw_label(SDL_Renderer *renderer, NeoMinkTextCache *cache, const char *text,
                       float x, float y, int pixels, SDL_Color color, bool monospace, NeoMinkFont *face)
{
    if (!*text) return true;
    const int raster_scale = SDL_clamp(cache->raster_scale, 1, 2);
    NeoMinkTextEntry *entry = NULL;
    for (int i = 0; i < NEOMINK_TEXT_SLOTS; ++i) {
        NeoMinkTextEntry *candidate = &cache->entries[i];
        if (candidate->text && candidate->pixels == pixels && candidate->raster == raster_scale &&
            candidate->monospace == monospace && candidate->face == face &&
            candidate->variant == (monospace ? code_variant : 0) && SDL_strcmp(candidate->text, text) == 0) {
            entry = candidate;
            break;
        }
    }
    if (!entry) {
        entry = &cache->entries[cache->next++ % NEOMINK_TEXT_SLOTS];
        release_entry(cache, entry);
        if (!make_entry(renderer, entry, text, pixels, monospace, face, raster_scale)) return false;
        cache->bytes += entry->bytes;
        for (unsigned int offset = 0; cache->bytes > 16 * 1024 * 1024 && offset < NEOMINK_TEXT_SLOTS; ++offset) {
            NeoMinkTextEntry *old = &cache->entries[(cache->next + offset) % NEOMINK_TEXT_SLOTS];
            if (old != entry) release_entry(cache, old);
        }
    }
    const SDL_FRect dst = {x + entry->left, y + entry->top, entry->width, entry->height};
    return SDL_SetTextureColorMod(entry->texture, color.r, color.g, color.b) &&
           SDL_SetTextureAlphaMod(entry->texture, color.a) &&
           SDL_RenderTexture(renderer, entry->texture, NULL, &dst);
}

bool neomink_label(SDL_Renderer *renderer, NeoMinkTextCache *cache,
                   const char *text, float x, float y, int pixels, SDL_Color color)
{
    return draw_label(renderer, cache, text, x, y, pixels, color, false, NULL);
}

bool neomink_label_monospace(SDL_Renderer *renderer, NeoMinkTextCache *cache,
                            const char *text, float x, float y, int pixels, SDL_Color color)
{
    return draw_label(renderer, cache, text, x, y, pixels, color, true, NULL);
}

bool neomink_font_width(NeoMinkFont *face, const char *text, int pixels, float *width)
{
    PangoLayout *layout = measure_layout(text, pixels, false, face);
    if (!layout) return false;
    PangoRectangle logical;
    pango_layout_get_pixel_extents(layout, NULL, &logical);
    *width = (float)logical.width;
    g_object_unref(layout);
    return true;
}

bool neomink_label_font(SDL_Renderer *renderer, NeoMinkTextCache *cache, NeoMinkFont *face,
                        const char *text, float x, float y, int pixels, SDL_Color color)
{
    return draw_label(renderer, cache, text, x, y, pixels, color, false, face);
}

void neomink_forget_font(NeoMinkTextCache *cache, NeoMinkFont *face)
{
    for (int i = 0; i < NEOMINK_TEXT_SLOTS; ++i)
        if (cache->entries[i].face == face) release_entry(cache, &cache->entries[i]);
}
