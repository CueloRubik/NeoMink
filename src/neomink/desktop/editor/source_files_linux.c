#define _GNU_SOURCE
#include <fcntl.h>
#include <stdio.h>
#include <sys/stat.h>
#include <unistd.h>

int editor_open_directory(const char *path)
{
    return open(path, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC);
}

int editor_open_subdirectory(int directory, const char *name)
{
    return openat(directory, name, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC);
}

int editor_open_source(int directory, const char *name)
{
    return openat(directory, name, O_RDONLY | O_NONBLOCK | O_NOFOLLOW | O_CLOEXEC);
}

int editor_create_staged(int directory, const char *name)
{
    return openat(directory, name, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, 0600);
}

int editor_remove_staged(int directory, const char *name)
{
    return unlinkat(directory, name, 0);
}

int editor_replace_source(int directory, const char *staged, const char *name, const struct stat *expected)
{
    struct stat observed;
    if (fstatat(directory, name, &observed, AT_SYMLINK_NOFOLLOW) != 0)
        return -1;
    if (expected->st_dev != observed.st_dev || expected->st_ino != observed.st_ino ||
        expected->st_size != observed.st_size ||
        expected->st_mtim.tv_sec != observed.st_mtim.tv_sec ||
        expected->st_mtim.tv_nsec != observed.st_mtim.tv_nsec ||
        expected->st_ctim.tv_sec != observed.st_ctim.tv_sec ||
        expected->st_ctim.tv_nsec != observed.st_ctim.tv_nsec)
        return 1;
    return renameat(directory, staged, directory, name);
}

#include <dirent.h>
#include <errno.h>
#include <string.h>

int editor_create_folder(int directory, const char *name)
{
    return mkdirat(directory, name, 0755);
}

static int regular_or_directory(int directory, const char *name, struct stat *info)
{
    if (fstatat(directory, name, info, AT_SYMLINK_NOFOLLOW) != 0) return -1;
    if (S_ISDIR(info->st_mode) || S_ISREG(info->st_mode)) return 0;
    errno = EINVAL;
    return -1;
}

int editor_move_entry(int parent, const char *name, int destination, const char *target)
{
    struct stat info;
    if (regular_or_directory(parent, name, &info) != 0) return -1;
    return renameat2(parent, name, destination, target, RENAME_NOREPLACE);
}

int editor_remove_entry(int parent, const char *name)
{
    struct stat info;
    if (regular_or_directory(parent, name, &info) != 0) return -1;
    return unlinkat(parent, name, S_ISDIR(info.st_mode) ? AT_REMOVEDIR : 0);
}

static int copy_regular(int source, int destination, const char *name, mode_t mode,
                        size_t *remaining)
{
    int output = openat(destination, name, O_WRONLY | O_CREAT | O_NOFOLLOW | O_EXCL | O_CLOEXEC,
                        mode & 0777);
    if (output < 0) return -1;
    char buffer[16384];
    int result = 0;
    for (;;) {
        const ssize_t count = read(source, buffer, sizeof(buffer));
        if (count < 0 && errno == EINTR) continue;
        if (count == 0) break;
        if (count < 0 || (size_t)count > *remaining) {
            if (count > 0) errno = EFBIG;
            result = -1;
            break;
        }
        *remaining -= (size_t)count;
        ssize_t written = 0;
        while (written < count) {
            const ssize_t amount = write(output, buffer + written, (size_t)(count - written));
            if (amount < 0 && errno == EINTR) continue;
            if (amount <= 0) break;
            written += amount;
        }
        if (written != count) {
            result = -1;
            break;
        }
    }
    const int error = errno;
    if (close(output) != 0 && result == 0) return -1;
    errno = error;
    return result;
}

static int copy_entry(int parent, const char *name, int destination, const char *target,
                      unsigned *entries, size_t *remaining, unsigned depth)
{
    if (depth > 24 || *entries == 0) {
        errno = EFBIG;
        return -1;
    }
    --*entries;
    int source = openat(parent, name, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC);
    if (source < 0) return -1;
    struct stat info;
    int result = -1;
    if (fstat(source, &info) == 0) {
        if (S_ISREG(info.st_mode)) {
            result = copy_regular(source, destination, target, info.st_mode, remaining);
        } else if (S_ISDIR(info.st_mode)) {
            if (mkdirat(destination, target, 0700) == 0) {
                int target_dir = editor_open_subdirectory(destination, target);
                int iterator_fd = dup(source);
                DIR *entries_dir = iterator_fd >= 0 ? fdopendir(iterator_fd) : NULL;
                if (!entries_dir && iterator_fd >= 0) close(iterator_fd);
                if (target_dir >= 0 && entries_dir) {
                    result = 0;
                    for (;;) {
                        errno = 0;
                        const struct dirent *entry = readdir(entries_dir);
                        if (!entry) {
                            if (errno) result = -1;
                            break;
                        }
                        if (!strcmp(entry->d_name, ".") || !strcmp(entry->d_name, "..")) continue;
                        if (copy_entry(source, entry->d_name, target_dir, entry->d_name,
                                       entries, remaining, depth + 1) != 0) {
                            result = -1;
                            break;
                        }
                    }
                }
                const int error = errno;
                if (entries_dir) closedir(entries_dir);
                if (target_dir >= 0) close(target_dir);
                errno = error;
            }
        } else {
            errno = EINVAL;
        }
    }
    const int error = errno;
    close(source);
    errno = error;
    return result;
}

int editor_copy_entry(int parent, const char *name, int destination, const char *target)
{
    unsigned entries = 4096;
    size_t remaining = 128 * 1024 * 1024;
    return copy_entry(parent, name, destination, target, &entries, &remaining, 0);
}
