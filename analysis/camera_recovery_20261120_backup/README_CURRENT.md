# 当前工程 ED

2026-11-20 相机手写数字 2、3、5 增加开口复判。

- ti60f225_oob_J7_J34_digit_openings_20261120.bit
- ti60f225_oob_J7_J34_digit_openings_20261120.hex

在 8×8 笔画轮廓中检查上下开口朝向及横笔位置。初判为 2、3、5 且开口证据充分时，按开口组合复判。证据不足时沿用已有轮廓规则。

使用 Efinity 2025.1 打开 ti60f225_oob.xml。构建和仿真记录见 doc/DIGIT_OPENINGS_20261120_BUILD.json。
