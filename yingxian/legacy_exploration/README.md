# 应县木塔 · 听声借光

Blender 程序化建模与 Godot 全塔探索工程。以公开建筑资料和影像为依据，表现木塔形制、材质和内部空间；楼梯连接、精简造像与创作道具属于数字推演，不是测绘或文保工程模型。

## 打开场景

- 浏览器版：双击 `web/打开网页版.command`（macOS）或 `web/打开网页版.bat`（Windows），随后在浏览器点击“进入木塔”；启动器需 Python 3，无需安装 Godot。不要直接双击 HTML，资源需经本地 HTTP 加载。
- macOS 当前工作区：双击 `打开木塔.command`。
- 其他电脑：安装 Godot 4.5 或更新的稳定版，在项目管理器导入 `godot/project.godot`，运行主场景。
- 模型编辑：使用 Blender 4.5 或更新版本打开 `yingxian_pagoda.blend`。
- 通用资产：`godot/assets/pagoda.glb`，内部包含模型与材质，米制；`model_manifest.json` 使用 Godot Y 向上的坐标。

## 操作

界面内提供操作说明。WASD 行走，鼠标观察，Esc 释放鼠标；Tab 切换外部环绕与漫游。楼层导航进入五个明层或四个暗层观察点，结构视图可暂时隐藏屋顶和墙体。暗层保持低矮净空，采用观察模式。

“听声借光”入口展示两面镜架、两件木响器、听音与观察锚点；可试听目标与候选节奏。完整谜题状态机、可调镜面的成功判定与登塔任务进度是后续设计，本版交付范围为建筑探索和交互预留。

## 文件

- `source/`：可重复执行的建模脚本、屋顶模块和尺寸参数。
- `godot/`：探索场景、控制脚本、声音、GLB、材质与节点配置。
- `web/`：可独立运行的 HTML / WebAssembly 导出、Mac / Windows 本地启动器。
- `renders/`：六张实际 Blender 模型渲染图。
- `docs/SOURCES.md`、`REFERENCE_INDEX.md`：公开来源、许可和真实影像查看记录。
- `docs/MODEL_NOTES.md`：测绘数据语义、建模估值与简化边界。
- `docs/GAME_DESIGN.md`：光声融合流程及后续原型验收条件。
- `docs/QA.md`：实际生成、导入、碰撞和性能检查记录。
- `GAME_CONTEXT.md`：后续继续制作游戏时的已定方向、接口和待办。

## 重新生成

在安装 Blender 的环境中执行：

```sh
blender --background --python-exit-code 1 --python source/build_pagoda.py
```

脚本按自身位置输出到本项目目录；加入 `-- --render` 可生成检查图，加入 `-- --render-only` 可从已有 `.blend` 渲染。Godot 通过 GLB 导入建筑；交互配置和脚本独立保留。`source/model_parameters.json` 记录本次参数；需改形体时修改脚本顶端参数，随后重建。

程序化木纹与石材贴图、基础木响音由本项目生成；公开照片未直接用作贴图。建筑名义通高 67.31m，五明四暗、五层六檐。并非某一测绘年份的完整现状复刻。

## 本次验证状态

Blender 已实际生成模型、保存工程并输出六张 1600×1600 图。Godot 4.5.1 已完成资产导入、36 项场景检查，以及庭院入口和四段层间楼梯的实际角色行走测试。桌面原生窗口未能在当前自动化环境启动；后续浏览器版已通过实际 WebGL 画面与操作检查，详情分别见 `docs/QA.md` 和 `docs/WEB_QA.md`。
