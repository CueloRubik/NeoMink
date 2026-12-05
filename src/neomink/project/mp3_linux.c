#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <mpg123.h>

void *neomink_decode_mp3(const void *encoded, size_t length, size_t limit,
                         int *channels, int *frequency, size_t *size)
{
    if (mpg123_init() != MPG123_OK) return NULL;
    mpg123_handle *decoder = mpg123_new(NULL, NULL);
    unsigned char *samples = NULL;
    size_t used = 0, capacity = 0;
    int stream_channels = 0;
    long stream_rate = 0;

    if (!decoder) goto fail;
    if (mpg123_param(decoder, MPG123_ADD_FLAGS, MPG123_QUIET, 0) != MPG123_OK ||
        mpg123_format_none(decoder) != MPG123_OK) goto fail;

    const long *rates;
    size_t rate_count;
    mpg123_rates(&rates, &rate_count);
    for (size_t i = 0; i < rate_count; ++i) {
        if (mpg123_format(decoder, rates[i], MPG123_MONO | MPG123_STEREO,
                          MPG123_ENC_SIGNED_16) != MPG123_OK) goto fail;
    }
    if (mpg123_open_feed(decoder) != MPG123_OK ||
        mpg123_feed(decoder, encoded, length) != MPG123_OK) goto fail;

    for (;;) {
        unsigned char block[8192];
        size_t count = 0;
        const int status = mpg123_read(decoder, block, sizeof block, &count);
        if (status == MPG123_NEW_FORMAT) {
            struct mpg123_frameinfo info;
            int ch, encoding;
            long rate;
            if (mpg123_getformat(decoder, &rate, &ch, &encoding) != MPG123_OK ||
                mpg123_info(decoder, &info) != MPG123_OK || info.layer != 3 ||
                rate < 8000 || rate > 96000 || (ch != 1 && ch != 2) ||
                encoding != MPG123_ENC_SIGNED_16 ||
                (stream_rate && (stream_rate != rate || stream_channels != ch))) goto fail;
            stream_rate = rate;
            stream_channels = ch;
        } else if (status != MPG123_OK && status != MPG123_DONE &&
                   status != MPG123_NEED_MORE) {
            goto fail;
        }
        if (count > limit - used) goto fail;
        if (count != 0) {
            const size_t needed = used + count;
            if (needed > capacity) {
                size_t next = capacity ? capacity * 2 : sizeof block;
                if (next < needed) next = needed;
                if (next > limit) next = limit;
                void *grown = realloc(samples, next);
                if (!grown) goto fail;
                samples = grown;
                capacity = next;
            }
            memcpy(samples + used, block, count);
            used = needed;
        }
        if (status == MPG123_DONE || status == MPG123_NEED_MORE) break;
        if (status == MPG123_OK && count == 0) goto fail;
    }

    if (!stream_channels || !used || used % (2 * stream_channels) != 0) goto fail;
    const uint16_t byte_order = 1;
    if (*(const unsigned char *)&byte_order != 1) {
        for (size_t i = 0; i < used; i += 2) {
            const unsigned char first = samples[i];
            samples[i] = samples[i + 1];
            samples[i + 1] = first;
        }
    }
    *channels = stream_channels;
    *frequency = (int)stream_rate;
    *size = used;
    mpg123_delete(decoder);
    mpg123_exit();
    return samples;

fail:
    free(samples);
    if (decoder) mpg123_delete(decoder);
    mpg123_exit();
    return NULL;
}

void neomink_release_mp3(void *samples)
{
    free(samples);
}
