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
