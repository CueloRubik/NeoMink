#define _POSIX_C_SOURCE 200809L
#include <fcntl.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>

int neoferret_open_asset(const char *root, const char *path)
{
    const int directory = O_RDONLY | O_DIRECTORY | O_CLOEXEC | O_NOFOLLOW;
    int project = open(root, directory);
    if (project < 0) return -1;
    int current = openat(project, "assets", directory);
    close(project);
    if (current < 0) return -1;
    const char *slash;
    while ((slash = strchr(path, '/')) != NULL) {
        size_t length = (size_t)(slash - path);
        char component[64];
        if (length == 0 || length >= sizeof(component)) {
            close(current);
            return -1;
        }
        memcpy(component, path, length);
        component[length] = '\0';
        int next = openat(current, component, directory);
        close(current);
        if (next < 0) return -1;
        current = next;
        path = slash + 1;
    }

    int asset = openat(current, path, O_RDONLY | O_CLOEXEC | O_NOFOLLOW | O_NONBLOCK);
    close(current);
    if (asset < 0) return -1;
    struct stat info;
    if (fstat(asset, &info) != 0 || !S_ISREG(info.st_mode) || info.st_nlink != 1) {
        close(asset);
        return -1;
    }
    return asset;
}
