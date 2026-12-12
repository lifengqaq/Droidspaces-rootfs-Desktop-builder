/* Chrome's Wayland DrmRenderNodeHandle requires a version before handing the
 * device to GBM. Report the actual CSF ABI for /dev/mali0. Zink provides the
 * GBM buffers and PanVK exports their dma-bufs without kernel DRM handles. */
#define _GNU_SOURCE
#include <dlfcn.h>
#include <fcntl.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/stat.h>
#include <unistd.h>
#include <xf86drm.h>

struct kbase_version { uint16_t major, minor; };
#define VERSION_CHECK_CSF _IOWR(0x80, 52, struct kbase_version)

drmVersionPtr drmGetVersion(int fd)
{
    struct stat device, mali;
    if (fstat(fd, &device) || !S_ISCHR(device.st_mode) ||
        stat("/dev/mali0", &mali) || device.st_rdev != mali.st_rdev) {
        drmVersionPtr (*next)(int) = dlsym(RTLD_NEXT, "drmGetVersion");
        return next(fd);
    }

    /* Negotiating the ABI changes kbase file state. Leave GBM's fd alone. */
    int probe = open("/dev/mali0", O_RDWR | O_CLOEXEC);
    if (probe < 0) return NULL;
    struct kbase_version abi = {0};
    int rc = ioctl(probe, VERSION_CHECK_CSF, &abi);
    close(probe);
    if (rc) return NULL;

    drmVersionPtr info = calloc(1, sizeof(*info));
    if (!info) return NULL;
    info->version_major = abi.major;
    info->version_minor = abi.minor;
    info->name = strdup("kbase");
    if (!info->name) {
        free(info);
        return NULL;
    }
    info->name_len = strlen(info->name);
    return info;
}
