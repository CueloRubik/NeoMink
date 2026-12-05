#include <stdbool.h>
#include <stdint.h>
#include <string.h>
#include <cairo.h>
#include <librsvg/rsvg.h>

static uint8_t straight_channel(unsigned int value, unsigned int alpha)
{
    if (alpha == 0) return 0;
    const unsigned int scaled = (value * 255 + alpha / 2) / alpha;
    return (uint8_t)(scaled > 255 ? 255 : scaled);
}

bool neomink_render_svg(const uint8_t *data, size_t size, int width, int height, uint8_t *rgba)
{
    GError *error = NULL;
    RsvgHandle *image = rsvg_handle_new_from_data(data, size, &error);
    if (!image) {
        g_clear_error(&error);
        return false;
    }

    cairo_surface_t *surface = cairo_image_surface_create(CAIRO_FORMAT_ARGB32, width, height);
    cairo_t *context = cairo_create(surface);
    const RsvgRectangle viewport = {0.0, 0.0, (double)width, (double)height};
    bool rendered = cairo_status(context) == CAIRO_STATUS_SUCCESS &&
                    rsvg_handle_render_document(image, context, &viewport, &error) &&
                    cairo_status(context) == CAIRO_STATUS_SUCCESS &&
                    cairo_surface_status(surface) == CAIRO_STATUS_SUCCESS;
    if (rendered) {
        cairo_surface_flush(surface);
        const uint8_t *pixels = cairo_image_surface_get_data(surface);
        const int stride = cairo_image_surface_get_stride(surface);
        for (int y = 0; y < height; ++y) {
            for (int x = 0; x < width; ++x) {
                uint32_t argb;
                memcpy(&argb, pixels + (size_t)y * stride + (size_t)x * 4, sizeof argb);
                const unsigned int alpha = argb >> 24;
                *rgba++ = straight_channel((argb >> 16) & 255, alpha);
                *rgba++ = straight_channel((argb >> 8) & 255, alpha);
                *rgba++ = straight_channel(argb & 255, alpha);
                *rgba++ = (uint8_t)alpha;
            }
        }
    }

    g_clear_error(&error);
    cairo_destroy(context);
    cairo_surface_destroy(surface);
    g_object_unref(image);
    return rendered;
}
