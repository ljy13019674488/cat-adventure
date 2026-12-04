# 合榫八方 · 应县木塔营造记

**状态：开发中，尚不能启动游戏。** 这是在原有 Godot 营造积木基础上开展的 Three.js 网页小游戏；目前保存设计稿、音频、字体及三个初步源码模块。入口程序和 UI 尚未实现。

从这里接续：[完整交接记录](docs/HANDOFF_2026-12-04.md)。

## 当前文件

- `docs/GAME_DESIGN_SCHEME1.md`：Antigravity 留下的方案一规格。
- `src/rules.js`：支承规则、供料、计分、奖励、撤销和存档。
- `src/timber.js`：参考原 Godot 模型编写的 Three.js 程序几何。
- `src/audio/AudioManager.js`：已有 MP3 的 Web Audio 加载与播放模块。
- `public/audio/`、`public/fonts/`、`CREDITS.md`：继承的素材和来源记录。

## 检查与启动条件

安装依赖后可运行：

```sh
npm ci
node tests/rules-smoke.mjs
npm run build
```

规则冒烟检查已通过。当前构建预期失败：`index.html` 引用的 `src/main.js` 尚不存在。不要将此目录视为可交付的游戏。需先补入口程序、场景与 UI 接线，再构建和做浏览器验收。

原有可玩 Godot 原型仍在相邻的 `../timber_builder/`，历史探索版在 `../legacy_exploration/`。
