# 应县木塔 · Godot 探索工程

用 Godot 4 打开此目录中的 `project.godot`，等待 GLB 及音频导入完成，然后运行主场景（F6 或 F5）。无需安装 Blender 即可探索已导出的场景。

## 操作

| 输入 | 功能 |
|---|---|
| 左键拖动 / 滚轮 | 环绕视角 / 缩放 |
| Tab | 环绕与步行模式切换 |
| WASD / Shift | 行走 / 快走 |
| 鼠标 / Esc | 环顾 / 释放鼠标 |
| 1–5 | 传送到对应明层 |
| 左侧楼层导航 | 明层步行、暗层固定观察点 |
| R | 返回庭院入口 |
| C | 隐藏 / 显示屋面、墙体等外围几何，碰撞保留 |
| G / E | 显示设计道具 / 打开“听声借光”说明 |
| H / F12 | 隐藏界面 / 保存截图到 Godot 用户目录 |

“听声借光”为交互预留与空间设计。本版可显示两面镜架、两件木响器和观察锚点，并试听原创合成木敲击声（目标节拍 0 / 0.35 / 1.8 秒，候选节拍 0 / 0.9 / 1.8 秒，每 6 秒循环）。未实现完整光路判定、任务状态和解谜完成流程。导入的建筑与玩法节点相互独立，可继续迭代。

## 资产接口

- `assets/pagoda.glb`：Blender 导出的建筑。构件名以 `roof`、`tile`、`wall`、`plaque` 开头的网格会在结构视图隐藏。
- `assets/model_manifest.json`：楼层、观察点、入口及玩法锚点；Godot 坐标，米制，Y 向上。
- `floors[].spawn` 是玩家脚底位置；`observations[].position` 是相机位置。
- `game_anchors` 中 `mirror` 坐标是镜面中心，`sounder` 坐标是发声木牌中心；支架分别向下延伸约 1.3 m 和 0.8 m。
- `assets/audio/wood_knock.wav`：本项目程序合成的短木敲击音，无外部录音素材。
- 中文优先使用随工程打包的 Noto Sans SC 子集（内部名称 Pagoda UI，SIL OFL 1.1）；桌面可回退系统字体。许可与来源见 `assets/fonts/`。

## 检查与截图

将下列 `Godot` 替换为实际可执行文件路径。

```bash
Godot --headless --path . --editor --import
Godot --headless --path . --script res://scripts/validate_scene.gd
Godot --headless --fixed-fps 60 --path . --script res://scripts/validate_stairs.gd
Godot --path . --resolution 1920x1080 -- --capture=/absolute/path/hero.png --capture-frame=180 --expected-size=1920x1080
```

截图必须使用图形渲染模式。额外参数支持 `--view=ming2`、`--view=an2`、`--orbit=front`、`--orbit=top`、`--orbit=detail`、`--structure`、`--game` 和 `--hide-ui`。截图后自动退出，日志包含 FPS 采样数据和实际 PNG 像素尺寸。

1440×900 是界面设计尺寸，1280×800 是默认启动窗口；`--resolution` 请求的窗口尺寸优先。`canvas_items + expand` 保持界面比例并适配窗口，不将 3D 固定渲染在 1440×900，也不在 16:9 窗口添加固定 16:10 黑边。3D 分辨率比例为 1.0。由于桌面 DPI 和窗口管理器可能影响最终尺寸，1080p 验证应以截图实际为 1920×1080 为准：`--expected-size=1920x1080` 不符时会报错并返回失败。headless 的虚拟窗口不能验证真实图形尺寸或 FPS。

自动检查涵盖模型导入、五明层与四暗层、楼层落脚点下方的碰撞、观察相机是否位于碰撞体内、玩法锚点和双声源。`validate_stairs.gd` 另外驱动 CharacterBody 从庭院经石阶进入明一层，并沿四段双跑楼梯经过中间平台到达上层，检查贯通性。光路检查针对碰撞代理；仍应目视检查材质、构件遮挡和光路空间。
