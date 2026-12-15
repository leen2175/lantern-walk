# lantern-walk（提灯漫游）

提灯漫游是一款 2D 俯视游戏。玩家在夜里提着一盏灯行走，只有灯火照亮的范围才看得清楚。

## 引擎版本

请使用 **Godot 4.8 稳定版**（`4.8-stable`，2026 年 12 月 10 日发布）打开本项目。下载地址：[Godot 4.8 stable](https://godotengine.org/download/archive/4.8-stable/)。

## 打开和运行

1. 安装 Godot 4.8 稳定版。
2. 启动 Godot，在项目管理器里选择「导入」。
3. 选中本仓库根目录中的 `project.godot`，然后打开项目。
4. 项目按 2D 配置：画面拉伸为 `canvas_items` / `expand`，渲染器为 Compatibility（OpenGL）。
5. 在编辑器中按 `F5`，或点击右上角的运行按钮，即可运行游戏。主场景是 `scenes/main.tscn`。用方向键或 WASD 移动，镜头会平滑跟随角色。

## 当前可玩的两关

- 庭院：在南门内出发，拿到钥匙后从北门进入第二关。
- 回廊：矮墙挡住直路，绕去侧廊找钥匙，再到北门结束试玩。钥匙不会带到下一关。东侧小院可进可出，有一块木牌作为可选线索。

两关各自是一个场景，共用 `scenes/courtyard_base.tscn`；出口通过 `next_scene_file` 指向下一关。当前未加入关卡下载或第三关。

## 参与贡献

请先阅读 [贡献说明](CONTRIBUTING.md)。改动从 issue 开始，再从 `main` 拉分支；一个 PR 只做一件事。

## 许可证

代码以 [MIT 许可证](LICENSE) 发布。版权所有 © 2026 leen2175。

结束文字用的字体是 Noto Sans SC Regular 的子集。来源和许可证见 [fonts/README.md](fonts/README.md)，许可证全文是 [SIL Open Font License 1.1](fonts/OFL.txt)。
