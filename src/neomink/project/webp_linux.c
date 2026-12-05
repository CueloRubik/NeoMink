#include <stddef.h>
#include <stdlib.h>
#include <webp/decode.h>

void *neomink_decode_webp(const uint8_t *data, size_t size, int *width, int *height)
{
    WebPBitstreamFeatures features;
    if (WebPGetFeatures(data, size, &features) != VP8_STATUS_OK ||
        features.has_animation || features.width < 1 || features.height < 1 ||
        features.width > 4096 || features.height > 4096)
        return NULL;
    const int stride = features.width * 4;
    const size_t bytes = (size_t)stride * features.height;
    uint8_t *pixels = malloc(bytes);
    if (!pixels) return NULL;
    if (!WebPDecodeRGBAInto(data, size, pixels, bytes, stride)) {
        free(pixels);
        return NULL;
    }
    *width = features.width;
    *height = features.height;
    return pixels;
}

void neomink_release_webp(void *pixels)
{
    free(pixels);
}
