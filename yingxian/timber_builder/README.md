# 应县木塔 · 营造积木

一个聚焦外部木构的 Godot 4.5.1 拼装原型。拖拽组合件、转准榫向、满足支承关系，再把八个方向闭合。用户于 2026-12-04 将方向由“借光入塔／听木巡塔”调整为营造积木；旧探索项目保留在旁边。

## 怎么玩

已经导出时，双击 `web/打开网页版.command`（macOS）或 `.bat`（Windows，需 Python 3），或运行：

```sh
python3 web/serve.py
```

浏览器通常打开 `http://127.0.0.1:8880/`；若端口被占用，以终端输出地址为准。不能用 `file://` 双击 HTML 直接加载 Godot。

- 左键按住下方构件卡片，拖到对应的发光接口后松手。
- Q / E：每次转向 45°，可先转好再拖，也可拖动中旋转。
- 右键拖动：环绕；滚轮：缩放；Z：撤销。
- 每层每类亲手接合两件后，“同制复用”可以补齐符合连接规则的位置；也可全部手装。
- 共 193 个组合件，使用复用时至少手装 49 件。完成五明四暗和塔刹后显示完成界面，可环绕欣赏或重开。
- 浏览器按同一网址保存进度；换浏览器或换端口不会自动共享。隐私模式、清除网站数据或浏览器存储限制可能丢失存档。

## 从源码运行或导出

用 Godot 4.5.1 打开 `godot/project.godot`，运行主场景。仓库不提交引擎缓存与可重新导出的 `.wasm/.pck` 大文件。

安装 Godot 对应版本的官方导出模板后：

```sh
python3 tools/export_web.py --godot /path/to/Godot
```

也可传入 `--template /path/to/web_nothreads_release.zip` 使用官方单线程模板。导出之后启动 `web/serve.py`。需要兼容 WebGL 2 / WebAssembly 的桌面浏览器；触屏操作尚未实现。

规则测试：

```sh
godot --headless --path godot --script res://scripts/validate_builder.gd
```

## 结构与边界

柱架 → 联枋 → 铺作 → 屋盖 → 暗层框架 → 上一明层 → 塔刹。此顺序服务于教学体验，不是对历史施工工序的断言。

- `godot/scripts/build_rules.gd`：连接依赖、方向检查、重复拼装、撤销与存档校验。
- `godot/scripts/timber_mesh.gd`：原生程序几何，柱梁、斗栱示意、灰瓦、椽条、暗层框架与塔刹。
- `godot/scripts/main.gd`：手动拖拽、视角、学习反馈、存档与完成流程。
- `docs/STRUCTURAL_BASIS.md`：资料来源，以及结构事实与游戏设计推导的区分。
- `docs/QA.md`：实际验证范围。

模型是基于公开资料的教学抽象。组合件不等于真实的一根木件；没有逐一复原每种榫卯和斗栱，没有做实际承载、抗震或保护工程验算。视觉仍属原型，需要继续打磨近距离节点、材质及营造引导。

Noto Sans SC 子集已改内部名称为 Pagoda UI，字体许可见 `godot/assets/fonts/OFL.txt`。Godot 导出许可见 `web/` 中许可文件。
