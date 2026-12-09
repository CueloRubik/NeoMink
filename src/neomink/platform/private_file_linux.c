#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <sys/file.h>
#include <sys/stat.h>
#include <unistd.h>

int neomink_open_private_file(const char *path, int lock)
{
    int flags = O_CLOEXEC | O_NOFOLLOW | O_NONBLOCK;
    flags |= lock ? O_CREAT | O_RDWR : O_RDONLY;
    int fd = open(path, flags, 0600);
    if (fd < 0) return -1;

    struct stat info;
    if (fstat(fd, &info) == 0 && S_ISREG(info.st_mode)) {
        if (!lock) return fd;
        int result;
        do {
            result = flock(fd, LOCK_EX);
        } while (result < 0 && errno == EINTR);
        if (result == 0) return fd;
    }

    close(fd);
    return -1;
}
