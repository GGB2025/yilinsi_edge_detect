# yilinsi_edge_detect

基于 Efinix Titanium Ti60F225 开发板的摄像头采集、DDR3 帧缓存、HDMI/MIPI 显示与手写数字识别工程。

当前工程使用 Efinity 2025.1，工程入口为 `ti60f225_oob.xml`。RTL 位于 `rtl/`，IP 配置位于 `ip/`，时序约束位于 `constr/`。

最新构建与位流说明见 `README_CURRENT.md`。

> 本仓库忽略 `outflow_*`、`work_*` 等构建中间目录；这些目录可通过构建脚本重新生成。
