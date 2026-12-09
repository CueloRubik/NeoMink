#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <zlib.h>

/* The caller has validated the ZIP records and positioned the input. */
int neomink_decode_entry(FILE *input, FILE *output, void *capture, int compression,
                         uint32_t compressed, uint32_t expanded, uint32_t expected_crc)
{
    unsigned char input_buffer[16384], output_buffer[16384];
    uint32_t remaining = compressed, written = 0;
    uLong crc = crc32(0, Z_NULL, 0);
    z_stream stream = {0};
    if (compression == 8 && inflateInit2(&stream, -MAX_WBITS) != Z_OK)
        return 0;

    int ok = 0;
    for (;;) {
        if (stream.avail_in == 0 && remaining > 0) {
            uInt length = remaining < sizeof(input_buffer) ? remaining : sizeof(input_buffer);
            if (fread(input_buffer, 1, length, input) != length) break;
            remaining -= length;
            stream.next_in = input_buffer;
            stream.avail_in = length;
        }

        const unsigned char *bytes;
        uInt count;
        int finished;
        if (compression == 0) {
            bytes = stream.next_in;
            count = stream.avail_in;
            stream.avail_in = 0;
            finished = remaining == 0;
        } else {
            stream.next_out = output_buffer;
            stream.avail_out = sizeof(output_buffer);
            int status = inflate(&stream, Z_NO_FLUSH);
            if (status != Z_OK && status != Z_STREAM_END) break;
            bytes = output_buffer;
            count = sizeof(output_buffer) - stream.avail_out;
            finished = status == Z_STREAM_END;
        }

        if (count > expanded - written) break;
        if (count != 0) {
            crc = crc32(crc, bytes, count);
            if (output && fwrite(bytes, 1, count, output) != count) break;
            if (capture) memcpy((unsigned char *)capture + written, bytes, count);
            written += count;
        }
        if (finished) {
            ok = remaining == 0 && stream.avail_in == 0 &&
                 written == expanded && crc == expected_crc;
            break;
        }
    }
    if (compression == 8) inflateEnd(&stream);
    return ok;
}
