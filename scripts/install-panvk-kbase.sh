#!/usr/bin/env bash
set -euo pipefail

SOURCE_DIR=""
ROOT_DIR=/

usage() {
    cat <<'EOF'
Usage: install-panvk-kbase.sh --source DIRECTORY [--root DIRECTORY]

Overlay the verified Debian arm64 PanVK + Zink Mesa runtime into a Debian 13
RootFS and select it for Vulkan and OpenGL applications.
EOF
}

die() {
    printf 'install-panvk-kbase: %s\n' "$*" >&2
    exit 1
}

while (($#)); do
    case "$1" in
        --source|--root)
            (($# >= 2)) || die "$1 requires a value"
            case "$1" in
                --source) SOURCE_DIR="$2" ;;
                --root) ROOT_DIR="$2" ;;
            esac
            shift 2
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *) die "unsupported argument: $1" ;;
    esac
done

[[ -d "$SOURCE_DIR" ]] || die '--source must name the staged Mesa runtime directory'
[[ -d "$ROOT_DIR/etc" && -d "$ROOT_DIR/usr" ]] || die '--root must name a prepared RootFS'
SOURCE_DIR="$(cd -- "$SOURCE_DIR" && pwd -P)"
ROOT_DIR="$(cd -- "$ROOT_DIR" && pwd -P)"
[[ -r "$ROOT_DIR/etc/os-release" ]] || die 'RootFS /etc/os-release is missing'
# shellcheck disable=SC1091
source "$ROOT_DIR/etc/os-release"
[[ "${ID:-}" == debian && "${VERSION_ID:-}" == 13 ]] || \
    die 'Mali PanVK kbase runtime currently requires Debian 13 ARM64'

ICD_REL="$(find "$SOURCE_DIR/usr/share/vulkan/icd.d" -maxdepth 1 -type f \
    -name 'panfrost_icd*.json' -printf '%P\n' 2>/dev/null | sort | head -n 1)"
[[ -n "$ICD_REL" ]] || die 'PanVK ICD manifest is missing'
[[ -f "$SOURCE_DIR/usr/lib/aarch64-linux-gnu/libvulkan_panfrost.so" ]] || \
    die 'PanVK Vulkan library is missing'
[[ -e "$SOURCE_DIR/usr/lib/aarch64-linux-gnu/dri/zink_dri.so" ]] || \
    die 'Zink DRI entry point is missing'
[[ -n "$(find "$SOURCE_DIR/usr/lib/aarch64-linux-gnu" -maxdepth 1 \
    -name 'libgallium*.so' -print -quit)" ]] || \
    die 'Gallium runtime library is missing'

cp -a "$SOURCE_DIR/." "$ROOT_DIR/"

mkdir -p "$ROOT_DIR/etc/profile.d"
environment_file="$ROOT_DIR/etc/environment"
[[ -f "$environment_file" ]] || : > "$environment_file"
temporary_file="$(mktemp "$ROOT_DIR/etc/environment.panvk.XXXXXXXX")"
awk '
    /^# BEGIN DROIDSPACES PANVK KBASE$/ { skip = 1; next }
    /^# END DROIDSPACES PANVK KBASE$/ { skip = 0; next }
    /^(VK_DRIVER_FILES|VK_ICD_FILENAMES|PANVK_KBASE_DEVICE|PAN_KMOD_RESTRICT_TO_BACKENDS|PANVK_KBASE_WSI_NATIVE|DISABLE_VK_SPOOF|MESA_LOADER_DRIVER_OVERRIDE|GALLIUM_DRIVER|FD_FORCE_KGSL)=/ { next }
    !skip { print }
' "$environment_file" > "$temporary_file"
{
    printf '%s\n' '# BEGIN DROIDSPACES PANVK KBASE'
    printf 'VK_DRIVER_FILES=/usr/share/vulkan/icd.d/%s\n' "$ICD_REL"
    printf 'VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/%s\n' "$ICD_REL"
    printf '%s\n' \
        'PANVK_KBASE_DEVICE=/dev/mali0' \
        'PAN_KMOD_RESTRICT_TO_BACKENDS=kbase' \
        'PANVK_KBASE_WSI_NATIVE=1' \
        'DISABLE_VK_SPOOF=1' \
        'MESA_LOADER_DRIVER_OVERRIDE=zink' \
        'GALLIUM_DRIVER=zink' \
        '# END DROIDSPACES PANVK KBASE'
} >> "$temporary_file"
mv -f "$temporary_file" "$environment_file"
chmod 0644 "$environment_file"

mkdir -p "$ROOT_DIR/etc/apt/preferences.d"
cat > "$ROOT_DIR/etc/apt/preferences.d/droidspaces-panvk-mesa" <<'EOF'
# PanVK and Zink must stay paired with the Mesa libraries built in this RootFS.
# Remove this file to return to distribution Mesa packages.
Package: libegl-mesa0 libglx-mesa0 libgl1-mesa-dri mesa-libgallium mesa-vulkan-drivers
Pin: version *
Pin-Priority: -1
EOF

cat > "$ROOT_DIR/etc/profile.d/panvk-kbase.sh" <<EOF
export VK_DRIVER_FILES=/usr/share/vulkan/icd.d/$ICD_REL
export VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/$ICD_REL
export PANVK_KBASE_DEVICE=/dev/mali0
export PAN_KMOD_RESTRICT_TO_BACKENDS=kbase
export PANVK_KBASE_WSI_NATIVE=1
export DISABLE_VK_SPOOF=1
export MESA_LOADER_DRIVER_OVERRIDE=zink
export GALLIUM_DRIVER=zink
EOF

printf 'Installed PanVK + Zink from %s\n' "$SOURCE_DIR"
printf 'Selected Vulkan ICD: /usr/share/vulkan/icd.d/%s\n' "$ICD_REL"
