#define _GNU_SOURCE
#include <fcntl.h>

int neomink_package_root(const char *path)
{
    return open(path, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC);
}

int neomink_package_child(int parent, const char *name, int directory)
{
    int flags = O_RDONLY | O_NOFOLLOW | O_CLOEXEC;
    flags |= directory ? O_DIRECTORY : O_NONBLOCK;
    return openat(parent, name, flags);
}
