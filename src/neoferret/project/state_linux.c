#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <stdio.h>
#include <sys/random.h>
#include <sys/stat.h>
#include <unistd.h>

static int child_directory(int parent, const char *name)
{
    if (mkdirat(parent, name, 0700) < 0 && errno != EEXIST)
        return -1;
    return openat(parent, name, O_RDONLY | O_DIRECTORY | O_CLOEXEC | O_NOFOLLOW);
}

static int open_namespace(const char *base, const char *id)
{
    int data = open(base, O_RDONLY | O_DIRECTORY | O_CLOEXEC);
    if (data < 0) return -1;
    int app = child_directory(data, "neoferret");
    close(data);
    if (app < 0) return -1;
    int state = child_directory(app, "state");
    close(app);
    if (state < 0) return -1;
    int project = child_directory(state, id);
    close(state);
    return project;
}

int neoferret_read_state(const char *base, const char *id, void *bytes, int capacity)
{
    int directory = open_namespace(base, id);
    if (directory < 0) return -1;
    int file = openat(directory, "state.txt", O_RDONLY | O_NONBLOCK | O_CLOEXEC | O_NOFOLLOW);
    int missing = file < 0 && errno == ENOENT;
    close(directory);
    if (file < 0) return missing ? 0 : -1;
    struct stat info;
    if (fstat(file, &info) < 0 || !S_ISREG(info.st_mode) || info.st_nlink > 1) {
        close(file);
        return -1;
    }
    int offset = 0;
    while (offset < capacity) {
        ssize_t size = read(file, (char *)bytes + offset, (size_t)(capacity - offset));
        if (size < 0 && errno == EINTR) continue;
        if (size < 0) { offset = -1; break; }
        if (size == 0) break;
        offset += (int)size;
    }
    close(file);
    return offset;
}

int neoferret_write_state(const char *base, const char *id, const void *bytes, int length)
{
    int directory = open_namespace(base, id);
    if (directory < 0) return -1;
    unsigned long long nonce;
    if (getrandom(&nonce, sizeof(nonce), 0) != (ssize_t)sizeof(nonce)) {
        close(directory);
        return -1;
    }
    char name[48];
    snprintf(name, sizeof(name), ".state-%016llx", nonce);
    int file = openat(directory, name, O_WRONLY | O_CREAT | O_EXCL | O_CLOEXEC | O_NOFOLLOW, 0600);
    if (file < 0) { close(directory); return -1; }
    int offset = 0;
    while (offset < length) {
        ssize_t size = write(file, (const char *)bytes + offset, (size_t)(length - offset));
        if (size < 0 && errno == EINTR) continue;
        if (size <= 0) break;
        offset += (int)size;
    }
    int ok = offset == length && fsync(file) == 0;
    if (close(file) != 0) ok = 0;
    if (ok) ok = renameat(directory, name, directory, "state.txt") == 0;
    if (ok) ok = fsync(directory) == 0;
    else unlinkat(directory, name, 0);
    close(directory);
    return ok ? 0 : -1;
}
