#include <stdbool.h>
#include <stddef.h>
#include <png.h>

bool neomink_decode_png(const void *data, size_t size, int width, int height, void *rgba)
{
    png_image image = {0};
    image.version = PNG_IMAGE_VERSION;
    bool decoded = false;
    if (png_image_begin_read_from_memory(&image, data, size) &&
        image.width == (png_uint_32)width && image.height == (png_uint_32)height) {
        image.format = PNG_FORMAT_RGBA;
        decoded = png_image_finish_read(&image, NULL, rgba, 0, NULL) != 0;
    }
    png_image_free(&image);
    return decoded;
}
