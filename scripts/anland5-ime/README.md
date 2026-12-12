# Niri 的 Android 输入法联动

配合 `anland5-mtk.yml` 的两个库使用。已在 Droidspaces、Anland 5.24-715e8e0 和 Niri 26.04（Anland 457a396b）测试。桥接库与 Niri 的 ABI 需要匹配。Android 库使用 5.24 的 `SystemIME` 接口。更新应用或 Niri 后需重新核对版本。

将 `anland-keyboard` 和 `anland-apps` 安装至容器 `/usr/local/bin`，设置执行权限。需要 Python 3、PyGObject、AT-SPI 2 和 Fuzzel。Niri 在 `config.kdl` 中使用 `spawn-at-startup "anland-keyboard" "watch"` 启动焦点监听器。`anland-apps` 切换应用菜单，`anland-keyboard toggle` 手动切换键盘。

使用 `gsettings set org.gnome.desktop.interface toolkit-accessibility true` 开启桌面辅助功能接口。Chrome 启动时增加 `--force-renderer-accessibility`，让网页编辑框报告焦点。Android 端取消键盘抬升桌面，对应 `keyboard_floating=true`。

AT-SPI 只用于检查控件角色、可编辑状态和边界。短按坐标通过会话运行目录内的 Unix 数据报传送。脚本不会读取输入内容。再次点按的定位已在单屏全宽平铺窗口中验证。自绘控件、浮窗和没有辅助功能支持的应用可以使用手动按钮。
