#define _GNU_SOURCE
#include <fcntl.h>
#include <stdio.h>

int neomink_publish_directory(const char *staged, const char *destination)
{
    return renameat2(AT_FDCWD, staged, AT_FDCWD, destination, RENAME_NOREPLACE);
}
