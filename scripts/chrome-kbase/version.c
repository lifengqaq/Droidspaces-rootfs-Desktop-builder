/* Chrome 159 statically links the libdrm version query. Translate only that
 * request for the Mali CSF node. GBM allocation and presentation use Mesa. */
#define _GNU_SOURCE
#include <drm.h>
#include <fcntl.h>
#include <stdarg.h>
#include <stdint.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/stat.h>
#include <sys/syscall.h>
#include <unistd.h>

struct kbase_version { uint16_t major, minor; };
#define VERSION_CHECK_CSF _IOWR(0x80, 52, struct kbase_version)

static int mali_version(struct drm_version *info)
{
    /* CSF negotiation is per open file. Leave the GBM fd untouched. */
    int probe = open("/dev/mali0", O_RDWR | O_CLOEXEC);
    if (probe < 0) return -1;
    struct kbase_version abi = {0};
    int rc = syscall(SYS_ioctl, probe, VERSION_CHECK_CSF, &abi);
    close(probe);
    if (rc) return rc;
    const char name[] = "kbase";
    info->version_major = abi.major;
    info->version_minor = abi.minor;
    info->version_patchlevel = 0;
    if (info->name) {
        size_t len = info->name_len < sizeof(name)-1 ? info->name_len : sizeof(name)-1;
        memcpy(info->name, name, len);
    }
    info->name_len = sizeof(name)-1;
    info->date_len = info->desc_len = 0;
    return 0;
}

int ioctl(int fd, unsigned long request, ...)
{
    va_list args;
    va_start(args, request);
    unsigned long arg = va_arg(args, unsigned long);
    va_end(args);
    if (request == DRM_IOCTL_VERSION) {
        struct stat device, mali;
        if (fstat(fd, &device) == 0 && S_ISCHR(device.st_mode) &&
            stat("/dev/mali0", &mali) == 0 && device.st_rdev == mali.st_rdev)
            return mali_version((struct drm_version *)arg);
    }
    return syscall(SYS_ioctl, fd, request, arg);
}
