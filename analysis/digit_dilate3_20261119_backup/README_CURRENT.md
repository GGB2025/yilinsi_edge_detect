# 当前工程 ED

2026-11-19 数字识别更新。使用 Efinity 2025.1 打开 ti60f225_oob.xml。

- ti60f225_oob_J7_J34_digit_largest_20261119.bit
- ti60f225_oob_J7_J34_digit_largest_20261119.hex

数字识别先对二值笔画做 5×5 膨胀，再按像素面积选取最大的八连通域。相机数字识别模式在 HDMI 左侧显示原图和目标框，右侧显示参与识别的膨胀后二值图。录像选帧同样逐帧只识别最大连通域。

RTL 仿真和工程时序验收已完成，实际画面待上板验证。构建记录见 doc/DIGIT_LARGEST_20261119_BUILD.json。
