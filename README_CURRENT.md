# 当前工程 ED

2026-11-20 修正启动后长时间停在 HDMI 彩条。

- ti60f225_oob_J7_J34_camera_recovery_20261120.bit
- ti60f225_oob_J7_J34_camera_recovery_20261120.hex

DDR 校准后释放相机复位，先配置 1920×1080 画幅，最后开启视频流。HDMI 等到 DDR 读出首帧后切换。首帧超时时自动重新初始化。相机手写数字 2、3、5 的开口复判保留。

显示首帧前，板载 led[1]、led[2]、led[3] 亮分别表示 DDR 已校准、CSI 已收到像素、DDR 已提交有效帧。

使用 Efinity 2025.1 打开 ti60f225_oob.xml。构建和仿真记录见 doc/CAMERA_RECOVERY_20261120_BUILD.json。
