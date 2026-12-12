# Chrome Wayland on the RMX5080

This directory records the changes used on Debian 13 arm64, Niri, Chrome 159 and the G720 MC7 build of PanVK with Zink. The standalone `chrome-kbase.yml` workflow builds `chrome-kbase.so`. It does not build a root filesystem.

`launcher.patch` targets the existing PanVK `/usr/local/bin/google-chrome` wrapper with the Anland IME settings. The wrapper loads `/usr/local/lib/droidspaces/chrome-kbase.so` for Chrome and its child processes. No system preload configuration is needed. On this kernel the adapter translates the DRM version request on the Mali device into a CSF query on a separate file descriptor. Mesa handles GBM buffer allocation and DMA-BUF export. Verify compatibility again when upgrading Chrome or the driver.

Use `DMD_CHROME_KBASE=off google-chrome` after closing Chrome to start with the previous ANGLE Vulkan settings. An existing browser process reuses its original switches when opening new windows. Explicit `--use-angle`, `--use-gl`, `--render-node-override` and `--video-threads` selections take precedence.

`mpv.conf` is for `~/.config/mpv/mpv.conf` with Debian mpv 0.40. Video output uses Wayland Vulkan. The MT6899 decoder at `/dev/video3` returned HyFBC `N12H`, unsupported by the installed GStreamer and FFmpeg playback paths. The configuration uses software decoding and a bounded decode queue. Chrome video playback on im.qq.com used FFmpegVideoDecoder. A GPU feature flag alone cannot confirm hardware decoding.
