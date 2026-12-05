#include <stddef.h>
#include <stdlib.h>
#include <turbojpeg.h>

void *neomink_decode_jpeg(const void *encoded, size_t size, int *width, int *height)
{
    tjhandle decoder = tjInitDecompress();
    if (!decoder) return NULL;

    unsigned char *rgb = NULL;
    int w, h, subsampling, colorspace;
    if (tjDecompressHeader3(decoder, encoded, size, &w, &h, &subsampling, &colorspace) == 0 &&
        (colorspace == TJCS_RGB || colorspace == TJCS_YCbCr || colorspace == TJCS_GRAY) &&
        w >= 1 && h >= 1 && w <= 4096 && h <= 4096) {
        rgb = malloc((size_t)w * h * 3);
        if (rgb && tjDecompress2(decoder, encoded, size, rgb, w, w * 3, h,
                                TJPF_RGB, TJFLAG_STOPONWARNING) != 0) {
            free(rgb);
            rgb = NULL;
        }
        if (rgb) {
            *width = w;
            *height = h;
        }
    }
    tjDestroy(decoder);
    return rgb;
}

void neomink_release_jpeg(void *rgb)
{
    free(rgb);
}
