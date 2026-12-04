# 音频与字体素材署名清单（CREDITS）

本项目所有音频与字体均来自可商用开源协议、原仓库自有资产或用户本人 Suno 账号生成内容：

## 1. 背景音乐（BGM）
- **`public/audio/bgm_atelier.mp3`**（《合榫八方 · 木作雅韵》）
  - **来源**：由用户本人 Suno Pro 账号经 `suno-mcp`（Model `v6`，Clip ID `121f90ea-9756-40ce-9d66-1fe073dcfd79`）纯器乐生成。
  - **后期处理**：按 `audio-analysis` 84 BPM 小节边界（第 2 小节 `5.324s` 至第 30 小节 `85.324s`）进行 1 小节交叉淡化无缝循环处理，响度归一化至 `-19 LUFS` 为木构音效保留中频空间。

## 2. 开源音效（SFX）
- **`place_wood.mp3` / `place_heavy.mp3`（底层木击成分）**
  - **来源**：原仓库 `dongwu233/cat-adventure` 中 `yingxian/legacy_exploration/godot/assets/audio/wood_knock.wav`。
- **`rotate.mp3`, `select.mp3`, `error.mp3`, `combo.mp3`, `ring_close.mp3`, `boon.mp3`, `reroll.mp3`, `undo.mp3` 及 `place_heavy.mp3` 低频叠加层**
  - **来源**：Kenney — *Interface Sounds (1.0)*（via `https://kenney.nl/assets/interface-sounds` / GitHub `Calinou/kenney-interface-sounds`）。
  - **协议**：Creative Commons Zero (**CC0 1.0 Universal** / Public Domain)，个人与商业项目均可自由使用。

## 3. 字体与结构依据
- **`public/fonts/PagodaUI.ttf`**：沿用原仓库 `Noto Sans SC` 子集字体（SIL Open Font License 1.1，详见 `public/fonts/OFL.txt`）。
- **应县木塔结构与比例依据**：沿用 `dongwu233/cat-adventure` 仓库 `yingxian/timber_builder/docs/STRUCTURAL_BASIS.md`。
