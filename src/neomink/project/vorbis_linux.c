#include <stddef.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <vorbis/vorbisfile.h>

typedef struct {
    const unsigned char *data;
    size_t size, position;
} MemorySource;

static size_t read_items(void *buffer, size_t item_size, size_t count, void *source)
{
    MemorySource *input = source;
    if (item_size == 0) return 0;
    const size_t available = (input->size - input->position) / item_size;
    if (count > available) count = available;
    const size_t bytes = count * item_size;
    if (bytes) memcpy(buffer, input->data + input->position, bytes);
    input->position += bytes;
    return count;
}

static int seek_memory(void *source, ogg_int64_t offset, int whence)
{
    MemorySource *input = source;
    size_t base;
    switch (whence) {
    case SEEK_SET: base = 0; break;
    case SEEK_CUR: base = input->position; break;
    case SEEK_END: base = input->size; break;
    default: return -1;
    }
    if (offset < -(ogg_int64_t)base || offset > (ogg_int64_t)(input->size - base))
        return -1;
    input->position = (size_t)((ogg_int64_t)base + offset);
    return 0;
}

static long tell_memory(void *source)
{
    const MemorySource *input = source;
    return (long)input->position;
}

void *neomink_decode_vorbis(const void *encoded, size_t length, size_t limit,
                            int *channels, int *frequency, size_t *size)
{
    MemorySource input = {encoded, length, 0};
    const ov_callbacks callbacks = {read_items, seek_memory, NULL, tell_memory};
    OggVorbis_File decoder;
    if (ov_open_callbacks(&input, &decoder, NULL, 0, callbacks) != 0) return NULL;
    unsigned char *samples = NULL;

    if (ov_streams(&decoder) != 1) goto fail;
    const vorbis_info *info = ov_info(&decoder, 0);
    if (!info || info->channels < 1 || info->channels > 2 ||
        info->rate < 8000 || info->rate > 96000) goto fail;
    const int ch = info->channels, rate = (int)info->rate;
    const size_t frame_bytes = (size_t)ch * 2;
    const ogg_int64_t frames = ov_pcm_total(&decoder, 0);
    if (frames <= 0 || frames > (ogg_int64_t)(limit / frame_bytes)) goto fail;
    const size_t capacity = (size_t)frames * frame_bytes;
    samples = malloc(capacity);
    if (!samples || ov_pcm_seek(&decoder, 0) != 0) goto fail;

    size_t used = 0;
    for (;;) {
        char block[8192];
        int link = 0;
        const long read = ov_read(&decoder, block, sizeof block, 0, 2, 1, &link);
        if (read == 0) break;
        if (read < 0 || link != 0 || (size_t)read > capacity - used) goto fail;
        memcpy(samples + used, block, (size_t)read);
        used += (size_t)read;
    }
    if (used != capacity) goto fail;
    *channels = ch;
    *frequency = rate;
    *size = used;
    ov_clear(&decoder);
    return samples;

fail:
    free(samples);
    ov_clear(&decoder);
    return NULL;
}
