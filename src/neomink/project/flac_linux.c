#include <stdbool.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <FLAC/stream_decoder.h>

typedef struct {
    const unsigned char *input;
    size_t length, offset;
    unsigned char *pcm;
    size_t used, capacity, limit;
    FLAC__uint64 expected_frames;
    unsigned int channels, frequency, bits;
    bool failed;
} FlacClip;

static FLAC__StreamDecoderReadStatus read_clip(const FLAC__StreamDecoder *decoder,
                                                FLAC__byte buffer[], size_t *bytes, void *context)
{
    (void)decoder;
    FlacClip *clip = context;
    if (*bytes == 0) return FLAC__STREAM_DECODER_READ_STATUS_ABORT;
    const size_t available = clip->length - clip->offset;
    if (*bytes > available) *bytes = available;
    if (*bytes == 0) return FLAC__STREAM_DECODER_READ_STATUS_END_OF_STREAM;
    memcpy(buffer, clip->input + clip->offset, *bytes);
    clip->offset += *bytes;
    return FLAC__STREAM_DECODER_READ_STATUS_CONTINUE;
}

static void read_metadata(const FLAC__StreamDecoder *decoder,
                          const FLAC__StreamMetadata *metadata, void *context)
{
    (void)decoder;
    if (metadata->type != FLAC__METADATA_TYPE_STREAMINFO) return;
    FlacClip *clip = context;
    const FLAC__StreamMetadata_StreamInfo *info = &metadata->data.stream_info;
    if (clip->channels || info->channels < 1 || info->channels > 2 ||
        info->sample_rate < 8000 || info->sample_rate > 96000 ||
        info->bits_per_sample < 8 || info->bits_per_sample > 24 ||
        info->total_samples > clip->limit / (2 * info->channels)) {
        clip->failed = true;
        return;
    }
    clip->channels = info->channels;
    clip->frequency = info->sample_rate;
    clip->bits = info->bits_per_sample;
    clip->expected_frames = info->total_samples;
}

static bool reserve_pcm(FlacClip *clip, size_t bytes)
{
    if (bytes > clip->limit - clip->used) return false;
    const size_t needed = clip->used + bytes;
    if (needed <= clip->capacity) return true;
    size_t next = clip->capacity ? clip->capacity * 2 : 8192;
    if (next < needed) next = needed;
    if (next > clip->limit) next = clip->limit;
    unsigned char *buffer = realloc(clip->pcm, next);
    if (!buffer) return false;
    clip->pcm = buffer;
    clip->capacity = next;
    return true;
}

static FLAC__StreamDecoderWriteStatus write_pcm(const FLAC__StreamDecoder *decoder,
                                                const FLAC__Frame *frame,
                                                const FLAC__int32 *const samples[], void *context)
{
    (void)decoder;
    FlacClip *clip = context;
    const FLAC__FrameHeader *header = &frame->header;
    if (clip->failed || !clip->channels || header->channels != clip->channels ||
        header->sample_rate != clip->frequency || header->bits_per_sample != clip->bits ||
        !reserve_pcm(clip, (size_t)header->blocksize * clip->channels * 2))
        return FLAC__STREAM_DECODER_WRITE_STATUS_ABORT;

    const int shift = (int)clip->bits - 16;
    for (unsigned int i = 0; i < header->blocksize; ++i) {
        for (unsigned int channel = 0; channel < clip->channels; ++channel) {
            int32_t value = samples[channel][i];
            if (shift < 0) value *= 1 << -shift;
            if (shift > 0) value /= 1 << shift;
            if (value < INT16_MIN) value = INT16_MIN;
            if (value > INT16_MAX) value = INT16_MAX;
            const uint16_t pcm = (uint16_t)value;
            clip->pcm[clip->used++] = (unsigned char)pcm;
            clip->pcm[clip->used++] = (unsigned char)(pcm >> 8);
        }
    }
    return FLAC__STREAM_DECODER_WRITE_STATUS_CONTINUE;
}

static void decoder_error(const FLAC__StreamDecoder *decoder,
                          FLAC__StreamDecoderErrorStatus status, void *context)
{
    (void)decoder;
    (void)status;
    FlacClip *clip = context;
    clip->failed = true;
}

void *neomink_decode_flac(const void *data, size_t length, size_t limit,
                          int *channels, int *frequency, size_t *size)
{
    FlacClip clip = {.input = data, .length = length, .limit = limit};
    FLAC__StreamDecoder *decoder = FLAC__stream_decoder_new();
    if (!decoder) return NULL;

    const bool initialized = FLAC__stream_decoder_set_md5_checking(decoder, true) &&
        FLAC__stream_decoder_init_stream(decoder, read_clip, NULL, NULL, NULL, NULL,
                                        write_pcm, read_metadata, decoder_error, &clip) ==
        FLAC__STREAM_DECODER_INIT_STATUS_OK;
    const bool decoded = initialized && FLAC__stream_decoder_process_until_end_of_stream(decoder) &&
        FLAC__stream_decoder_get_state(decoder) == FLAC__STREAM_DECODER_END_OF_STREAM;
    const bool checksum = initialized && FLAC__stream_decoder_finish(decoder);
    FLAC__stream_decoder_delete(decoder);

    if (!decoded || !checksum || clip.failed || !clip.used || !clip.channels ||
        (clip.expected_frames && clip.used / (2 * clip.channels) != clip.expected_frames)) {
        free(clip.pcm);
        return NULL;
    }
    *channels = (int)clip.channels;
    *frequency = (int)clip.frequency;
    *size = clip.used;
    return clip.pcm;
}
