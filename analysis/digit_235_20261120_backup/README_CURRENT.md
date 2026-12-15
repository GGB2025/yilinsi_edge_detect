# 当前工程 ED

2026-11-20 视频启动和录像菜单更新。使用 Efinity 2025.1 打开 ti60f225_oob.xml。

- ti60f225_oob_J7_J34_camera_startup_20261120.bit
- ti60f225_oob_J7_J34_camera_startup_20261120.hex

HDMI 启动与 MIPI 菜单屏初始化解耦，等待 DDR 校准和完整相机帧时显示彩条，就绪后在垂直消隐切换到摄像头画面。删除录像数字识别，保留普通回放和相机数字识别。

RTL 仿真和工程时序验收已完成，实际画面待上板验证。构建记录见 doc/CAMERA_STARTUP_20261120_BUILD.json。
