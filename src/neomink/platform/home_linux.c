#include "home_linux.h"
#include <png.h>

static const SDL_Color page = {24, 20, 36, 255}, panel = {34, 28, 49, 255};
static const SDL_Color hero = {55, 38, 77, 255}, border = {94, 72, 119, 255};
static const SDL_Color ink = {249, 240, 255, 255}, muted = {202, 184, 221, 255};
static const SDL_Color accent = {211, 165, 250, 255}, hoverFill = {56, 39, 76, 255};
static const char *const actionTitles[] = {"New project", "Open package", "Open folder"};

SDL_Texture *neomink_home_logo(SDL_Window *window, SDL_Renderer *renderer, const char *path)
{
    if (!path || !path[0]) return NULL;
    png_image image = {0};
    image.version = PNG_IMAGE_VERSION;
    SDL_Texture *logo = NULL;
    if (!png_image_begin_read_from_file(&image, path) ||
        !image.width || !image.height || image.width > 256 || image.height > 256)
        goto done;
    image.format = PNG_FORMAT_RGBA;
    unsigned char *pixels = SDL_malloc(PNG_IMAGE_SIZE(image));
    if (!pixels) goto done;
    if (png_image_finish_read(&image, NULL, pixels, 0, NULL)) {
        SDL_Surface *surface = SDL_CreateSurfaceFrom((int)image.width, (int)image.height,
                                SDL_PIXELFORMAT_RGBA32, pixels, (int)image.width * 4);
        if (surface) {
            SDL_SetWindowIcon(window, surface);
            if (renderer) logo = SDL_CreateTextureFromSurface(renderer, surface);
            if (logo && (!SDL_SetTextureBlendMode(logo, SDL_BLENDMODE_BLEND) ||
                         !SDL_SetTextureScaleMode(logo, SDL_SCALEMODE_LINEAR))) {
                SDL_DestroyTexture(logo);
                logo = NULL;
            }
            SDL_DestroySurface(surface);
        }
    }
    SDL_free(pixels);

done:
    png_image_free(&image);
    return logo;
}

static SDL_FRect action_rect(int index)
{
    return index < HOME_PRIMARY ? (SDL_FRect){32 + 195 * index, 325, 178, 100}
                                : (SDL_FRect){650, 175 + 77 * (index - HOME_PRIMARY), 300, 67};
}

int neomink_home_hit(float x, float y, int count)
{
    for (int i = 0; i < HOME_PRIMARY + count; ++i) {
        const SDL_FRect r = action_rect(i);
        if (x >= r.x && x < r.x + r.w && y >= r.y && y < r.y + r.h) return i;
    }
    return -1;
}

static bool color(SDL_Renderer *r, SDL_Color c)
{
    return SDL_SetRenderDrawColor(r, c.r, c.g, c.b, c.a);
}

static bool box(SDL_Renderer *r, SDL_FRect rect, SDL_Color fill, SDL_Color stroke)
{
    return color(r, fill) && SDL_RenderFillRect(r, &rect) && color(r, stroke) &&
           SDL_RenderRect(r, &rect);
}

static bool mark(SDL_Renderer *r, float x, float y, float size, SDL_Color c)
{
    const SDL_FPoint diamond[] = {{x, y - size}, {x + size, y}, {x, y + size},
                                   {x - size, y}, {x, y - size}};
    return color(r, c) && SDL_RenderLines(r, diamond, SDL_arraysize(diamond)) &&
           SDL_RenderLine(r, x - size, y, x + size, y) &&
           SDL_RenderLine(r, x, y, x, y + size);
}

static bool glyph(SDL_Renderer *r, int type, float x, float y)
{
    if (!color(r, accent)) return false;
    if (type == 0) {
        const SDL_FPoint sheet[] = {{x + 3, y + 1}, {x + 18, y + 1}, {x + 25, y + 8},
                                   {x + 25, y + 27}, {x + 3, y + 27}, {x + 3, y + 1}};
        return SDL_RenderLines(r, sheet, SDL_arraysize(sheet)) &&
               SDL_RenderLine(r, x + 18, y + 1, x + 18, y + 8) &&
               SDL_RenderLine(r, x + 18, y + 8, x + 25, y + 8) &&
               SDL_RenderLine(r, x + 8, y + 16, x + 20, y + 16) &&
               SDL_RenderLine(r, x + 14, y + 10, x + 14, y + 22);
    }
    if (type == 1) {
        const SDL_FPoint package[] = {{x, y + 10}, {x + 5, y + 3}, {x + 23, y + 3},
                                    {x + 28, y + 10}, {x + 28, y + 26}, {x, y + 26}, {x, y + 10},
                                    {x + 28, y + 10}};
        const SDL_FRect tab = {x + 11, y + 10, 6, 7};
        return SDL_RenderLines(r, package, SDL_arraysize(package)) && SDL_RenderRect(r, &tab);
    }
    const SDL_FPoint folder[] = {{x, y + 24}, {x, y + 4}, {x + 10, y + 4}, {x + 14, y + 9},
                                  {x + 28, y + 9}, {x + 28, y + 24}, {x, y + 24}};
    return SDL_RenderLines(r, folder, SDL_arraysize(folder));
}

static bool line_text(SDL_Renderer *r, NeoMinkTextCache *cache, const char *value,
                      int x, int y, int width, int pixels, SDL_Color c)
{
    const SDL_Rect clip = {x, y, width, pixels + 12};
    if (!SDL_SetRenderClipRect(r, &clip)) return false;
    const bool drawn = neomink_label(r, cache, value, x, y, pixels, c);
    return SDL_SetRenderClipRect(r, NULL) && drawn;
}

static bool draw_hero(SDL_Renderer *r, NeoMinkTextCache *cache)
{
    if (!box(r, (SDL_FRect){32, 95, 568, 204}, hero, border)) return false;
    if (!color(r, border)) return false;
    for (int i = 0; i < 13; ++i) {
        const float x = 407 + i * 13.0f;
        const SDL_FPoint contour[] = {{x, 96}, {x - 5, 132}, {x - 14, 170},
                                      {x - 29, 211}, {x - 50, 254}, {x - 77, 298}};
        if (!SDL_RenderLines(r, contour, SDL_arraysize(contour))) return false;
    }
    for (int i = 0; i < 3; ++i) {
        if (!mark(r, 500, 197, 36 + i * 14, i == 0 ? accent : border)) return false;
    }
    return neomink_label(r, cache, "Project workspace", 58, 150, 36, ink) &&
           neomink_label(r, cache, "Create, open or resume a NeoMink project.", 60, 213, 16, muted);
}

bool neomink_draw_home(SDL_Renderer *r, NeoMinkTextCache *cache, SDL_Texture *logo,
                       const char *version,
                       const char *const *recent, int count, int focus, int hover, bool drop)
{
    if (!color(r, page) || !SDL_RenderClear(r) ||
        (logo && !SDL_RenderTexture(r, logo, NULL, &(SDL_FRect){31, 21, 51, 51})) ||
        !neomink_label(r, cache, "NeoMink", logo ? 91 : 32, 30, 26, ink) ||
        !line_text(r, cache, version, 814, 38, 154, 14, muted) ||
        !color(r, border) || !SDL_RenderLine(r, 32, 73, 968, 73) ||
        !draw_hero(r, cache) ||
        !box(r, (SDL_FRect){632, 95, 336, 436}, panel, border) ||
        !neomink_label(r, cache, "Recent projects", 652, 126, 21, ink)) return false;

    for (int i = 0; i < HOME_PRIMARY + count; ++i) {
        const SDL_FRect rect = action_rect(i);
        const SDL_Color fill = hover == i ? hoverFill : panel;
        if (!box(r, rect, fill, focus == i ? accent : border)) return false;
        if (i < HOME_PRIMARY) {
            static const int labelOffsets[] = {43, 34, 43};
            if (!glyph(r, i, rect.x + 75, rect.y + 17) ||
                !neomink_label(r, cache, actionTitles[i], rect.x + labelOffsets[i], rect.y + 57, 16, ink))
                return false;
        } else {
            const char *entry = recent[i - HOME_PRIMARY];
            const bool folder = entry[0] == 'D';
            if (!glyph(r, folder ? 2 : 1, rect.x + 13, rect.y + 18) ||
                !line_text(r, cache, entry + 1, rect.x + 53, rect.y + 9, 233, 16, ink) ||
                !neomink_label(r, cache, folder ? "PROJECT FOLDER" : "MINK PACKAGE",
                               rect.x + 53, rect.y + 35, 11, muted))
                return false;
        }
    }
    if (count == 0 &&
        (!mark(r, 800, 247, 27, border) ||
         !neomink_label(r, cache, "No recent projects", 725, 297, 16, ink) ||
         !neomink_label(r, cache, "Open or create a project to start.", 681, 329, 14, muted)))
        return false;

    const SDL_FRect target = {32, 459, 568, 72};
    const SDL_Color guide = drop ? accent : border;
    if (!color(r, drop ? hero : panel) || !SDL_RenderFillRect(r, &target) || !color(r, guide))
        return false;
    for (int x = 32; x < 600; x += 12) {
        if (!SDL_RenderLine(r, x, 459, x + 6, 459) || !SDL_RenderLine(r, x, 531, x + 6, 531))
            return false;
    }
    for (int y = 459; y < 531; y += 12) {
        if (!SDL_RenderLine(r, 32, y, 32, y + 6) || !SDL_RenderLine(r, 600, y, 600, y + 6))
            return false;
    }
    return SDL_RenderLine(r, 316, 469, 316, 489) &&
           SDL_RenderLine(r, 307, 480, 316, 489) && SDL_RenderLine(r, 316, 489, 325, 480) &&
           neomink_label(r, cache, "Drop a .mink file or project folder here", 159, 499, 16,
                         drop ? accent : muted) &&
           color(r, border) && SDL_RenderLine(r, 32, 558, 968, 558) &&
           neomink_label(r, cache, "Tab to move  /  Enter to open  /  Esc to close", 32, 575, 14, muted) &&
           SDL_RenderPresent(r);
}
