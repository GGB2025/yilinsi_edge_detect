# 当前工程 ED

使用 Efinity 2025.1 打开 `ti60f225_oob.xml`。器件 Ti60F225，相机 J9，菜单屏 J7/J34，HDMI 输出 1920×1080。

2026-11-13 生成的烧录文件：

- `ti60f225_oob_J7_J34_blackhat_ccl_fit_20261113.bit`（JTAG）
- `ti60f225_oob_J7_J34_blackhat_ccl_fit_20261113.hex`（Flash）

这版增加纸面黑帽阴影抑制、数字连通域和特征分类、HDMI 数字框、矩形四边最小二乘拟合。改版说明见 `doc/VISION_BLACKHAT_CCL_FIT.md`，编译与时序记录见 `doc/VISION_BLACKHAT_CCL_FIT_BUILD.json`。照片数字和旋转矩形均已通过仿真，尚未上板实测。原有两条 MIPI 时序例外仍在。

2026-11-02 的 `replay_ink` BIT/HEX 保留用于回退。毫米测量标定见 `doc/SHAPE_MM_CALIBRATION.json`。

重新编译：`powershell -ExecutionPolicy Bypass -File tools/build_project.ps1 -Seed 5 -PlacerEffort 2 -MaxThreads 8`。工程不依赖归档目录。检查源文件和烧录文件清单可运行 `tools/verify_project.py`。

