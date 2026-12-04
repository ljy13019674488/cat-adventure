# 浏览器版验证记录

日期：2026-12-03。引擎为 Godot 4.5.1，使用官方单线程 Web release 模板；网页与引擎、场景数据、中文字体均在交付目录中，不依赖第三方 CDN。

## 已完成

- 导出 `index.html`、JavaScript、WebAssembly、PCK 与音频 worklet；打包中文界面字形。页面先显示入口，点击后加载场景。
- 在本机 HTTP 地址通过实际浏览器加载，模型、材质、中文界面均显示正常；浏览器状态确认 5 个明层、4 个暗层观察点，`modelLoaded=true`、`fontBundled=true`、`ready=true`。
- 实际进入明二、明五和暗二观察点；切换结构视图与道具显示。明五角色落脚高度约 49.585m，与模型楼面相符。
- Web 使用 V 切换模式、WASD 行走和左键拖动环顾。键盘输入后观察到角色坐标改变，拖动后画面方向改变；不依赖 pointer lock。完整楼梯路线的自动角色测试记录仍见 `QA.md`。
- 点击设计说明内的试听按钮，确认 `soundPreview=true`，木响器动作预览启用；未对用户音频设备进行听感测试。
- 修复暗层观察标记在相机近处遮挡画面的问题，并缩小／换行道具标签。
- 本地服务 18 项 HTTP 检查通过：GET/HEAD、WASM MIME、gzip 协商、长度、无压缩回退、路径边界及端口占用回退。仅监听 `127.0.0.1`。

## 性能观察

测试表面为本机 ChatGPT 内嵌浏览器，实际 canvas 属性与 CSS 尺寸均设为 **1920×1080**，不是只设置界面逻辑尺寸。塔外、明二内部、暗二和明五的短时帧率读数约 **59–61 FPS**。Godot 界面逻辑空间为 1600×900，经 canvas_items 缩放至实际画布。

这是当前设备上的短时交互观察，不是跨硬件基准或全程最低帧率保证。移动端触控、Safari/Firefox 等其他浏览器及长时间运行未覆盖。

## 导出与使用约束

- 不直接双击 HTML；通过随包启动器或普通 HTTP/HTTPS 静态服务打开。启动器需要 Python 3，浏览器运行无需安装 Godot。
- Web 单线程模式不需要 SharedArrayBuffer 或跨源隔离头。选择该模式是为了便于本地和普通静态部署。
- 现有版本仍是建筑探索与光声设计预览。镜面可调光路、受光判定、任务进度和完整解谜没有因此自动完成。
- 桌面原生窗口的应用注册问题仍属于原测试环境限制；此次 WebGL 实测覆盖的是浏览器版。

## 来源与复现

Godot 官方文档：[Web 导出](https://docs.godotengine.org/en/4.5/tutorials/export/exporting_for_web.html)、[自定义 HTML 壳](https://docs.godotengine.org/en/4.5/tutorials/platform/web/customizing_html5_shell.html)。

源文件为 `godot/web_shell.html`、`godot/export_presets.cfg` 和 `godot/scripts/main.gd`。在安装匹配的 Godot 4.5.1 Web 导出模板后，从项目目录运行：

```sh
Godot --headless --path . --export-release Web ../web/index.html
```

保留 `web/cover.png` 与本地启动器。重新导出后，应重新生成 `.gz` 或删除旧的 `.gz`；启动器在压缩文件过期时会回退原始文件。下载压缩包省略重复的 `.gz` 副本，解压后仍可直接通过启动器运行。
