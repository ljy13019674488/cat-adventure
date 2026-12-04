# 构建与验证记录

日期：2026-12-03，Asia/Shanghai。此文件区分实际执行结果与未完成的图形检查。

## 实际交付

| 项目 | 结果 |
|---|---|
| Blender | 4.5.3 LTS，官方 macOS ARM64 发行版 |
| Godot | 4.5.1 stable，官方发行版 |
| 场景单位 | 米，Blender Z-up → GLB / Godot Y-up |
| 建筑名义高度 | 67.31 m（设计尺度，不是重新实测） |
| 网格对象 | 315，包括碰撞代理 |
| 顶点／三角形 | 333,968 / 476,750，包括碰撞代理；不是单帧绘制统计 |
| 材质 | 自制颜色纹理、金属度／粗糙度参数；GLB 内嵌纹理，`.blend` 打包纹理 |
| 图像 | 六张 1600×1600 Blender Cycles CPU 渲染图，32 samples |

模型于 01:08:44 最后重建导出，包含加宽楼梯转折平台、栏杆碰撞及第二听音点。六张渲染于此前同一外观版本生成；最后变化局限于西侧楼梯平台、栏杆碰撞和玩法坐标，不改变这六个视角所展示的外观主体。图像不是 Godot 截图。

## 已执行的检查

1. 在 Blender 桌面 Python Console 运行交付的 `source/build_pagoda.py`，实际生成并保存 `.blend`、GLB、参数和 manifest；多次重建成功。
2. 实际渲染并目视检查全塔斜侧、正面、俯视屋顶、入口、明二内部、暗层梁架。图中佛像是精简体量，未声称复制原造像。
3. Godot 重新导入最终 GLB，网格、材质和 `-colonly` 碰撞代理可加载。
4. `validate_scene.gd`：36 项检查 PASS。包含五明层落脚射线、动态角色落地与高度保持、四暗层观察相机碰撞净空、玩法锚点、两个位置声源，以及两段预留光路。
5. `validate_stairs.gd`：使用实际 CharacterBody3D、60 Hz `move_and_slide`，从庭院经石阶进入明一，再分别走完四组双跑楼梯及中间平台。全部 PASS，无卡住／跌落。
6. `validate_ui.gd`：无界面检查主界面与说明面板的可见控件边界、当前系统字体的中文样本文字，PASS。这只能验证排版几何和字形存在，不能替代实际图形画面检查。

| 路段 | 最终脚底高度（m，近似） | 结果 |
|---|---:|---|
| 庭院 → 明一 | 4.393 | PASS |
| 明一 → 明二 | 19.794 | PASS |
| 明二 → 明三 | 30.594 | PASS |
| 明三 → 明四 | 40.393 | PASS |
| 明四 → 明五 | 49.594 | PASS |

上述通行测试检查确定路线，不能证明所有可能走法都不会遇到边角碰撞。光路检查针对简化碰撞代理，不是完整的视觉遮挡与反射谜题测试。

原始日志随包保留在 `docs/validation/`。其中系统证书读取、用户数据目录及编辑器缓存写入提示来自受限的 macOS 执行环境；脚本仍完成并输出 PASS。不要把这些提示误写成“零警告”。

## 交付包独立性

交付候选包已经解压到全新目录，确认没有 `.godot` 缓存后重新导入，并再次通过场景与楼梯验证。GLB 的八张图像全部内嵌，所有缓冲数据也在同一文件内；Godot 提取出的八张材质 PNG 与 GLB 内部数据逐一匹配。交付包排除缓存、Python 字节码和 Blender 备份，保留导入设置和可执行启动器权限。

## 尚未验证的项目与原因

- Godot 图形模式在当前 shell 环境启动后以 134 退出，未产生可用图形日志；系统崩溃记录显示 SIGABRT 位于 `_RegisterApplication` → `NSApplication sharedApplication` → `OS_MacOS_NSApp` 的早期应用注册阶段。桌面自动化尝试获取 Godot 窗口也超时。因此本轮没有 Godot 实际运行截图、GUI 可读性结论或帧率成绩。
- 1080p ≥30 FPS 是待实测目标，本文件不声明达成。自动导入 LOD 已开启，但网格数量或 headless 测试不能证明目标帧率。
- 鼠标捕获、中文系统字体回退、音频设备播放和人工探索舒适度仍需普通桌面会话实测。
- Blender `--background` 在当前受限 shell 的 Metal 初始化阶段崩溃；相同脚本通过 Blender 桌面执行成功。CLI 命令可复用，但本轮没有在这个沙盒中完成后台渲染。
- 完整镜面调整、受光成功判定、记录任务和声学遮挡尚未实现；这是已约定的下一轮游戏切片，不计作本轮建筑功能。

## 可复现命令

在 `godot/` 目录，将 `Godot` 替换为本机可执行文件。受限环境下应将日志写入可写目录。

```sh
Godot --headless --editor --path . --import --log-file /absolute/writable/import.log
Godot --headless --path . --script res://scripts/validate_scene.gd --log-file /absolute/writable/scene.log
Godot --headless --fixed-fps 60 --path . --script res://scripts/validate_stairs.gd --log-file /absolute/writable/stairs.log
Godot --headless --path . --script res://scripts/validate_ui.gd --log-file /absolute/writable/ui.log
Godot --path . --resolution 1920x1080 --log-file /absolute/writable/graphics.log -- --capture=/absolute/writable/hero.png --capture-frame=600 --expected-size=1920x1080
```

最后一条需要真实桌面图形会话。可追加 `--view=ming2`、`--view=an2`、`--structure`、`--game`。保存截图后自动退出，日志输出 FPS 采样；应结合窗口尺寸、渲染设备和至少外部／内部两个场景来判断性能，不能只引用瞬时最高值。
