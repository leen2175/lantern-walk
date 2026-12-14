# 贡献说明

感谢你愿意为 lantern-walk（提灯漫游）出力。提交改动前，请按下面的约定来。

## 从 issue 开始

改动从 issue 开始。先开一个新 issue，写清要改什么、为什么改；或者在已有 issue 下留言，认领它。有了关联的 issue 之后，再从 `main` 拉取分支开发。不要直接在 `main` 上提交。

## 一个 PR 只做一件事

一个 pull request 只做一件事。PR 说明里写明关联的 issue 编号，例如 `Closes #12`。互不相关的改动请拆成不同的 PR。

## 合并前要能打开并运行

合并前，这次改动必须能在约定的 Godot 版本里打开并运行：**Godot 4.8 稳定版**（`4.8.stable`）。请用这一版本导入仓库根目录的 `project.godot`，按 `F5` 运行主场景 `scenes/main.tscn`，确认项目能打开、游戏能跑起来。下载地址：[Godot 4.8 stable](https://godotengine.org/download/archive/4.8-stable/)。

## 许可证

提交的代码以 [MIT 许可证](LICENSE) 授权。版权声明见仓库根目录的 `LICENSE`。

素材（图片、音频、字体等）必须在提交说明或随附文件里注明来源和许可证。来源或许可证不明的素材不要提交。

## 谁审查、谁合并

仓库所有者 [leen2175](https://github.com/leen2175) 审查并合并 pull request。贡献者不要合并自己的 PR。
