# 界面文字字体

`NotoSansSC-Regular-subset.ttf` 是 **Noto Sans SC Regular**（版本 2.004）的子集，只收录当前界面用到的字形：

- 结束语「六个庭院都走完了。这一版到这里结束。」
- 结束卡上的「重新开始」
- 门口提示「还要先找到钥匙。」
- 拾取提示「已拾取钥匙」。
- 查看提示「按 E 或点击查看」与收起提示「按 E 或点击收起」。
- 六关入场卡的编号、名称和主题（见对应场景的 `LevelIntro` 配置）。
- 各关景点的查看卡片（见对应场景 `ExamineSpots` 下的 `spot_title` / `spot_text`）。

这份子集由 `fonts/regenerate_subset.py` 生成：脚本从 `scenes/` 和 `scripts/` 收集界面文字，再从完整的 Noto Sans SC 2.004 里抽出需要的字形。改了界面文字后重新生成即可，新增的句子不会再缺字形。

## 怎么重新生成

1. 安装依赖：Python 3.9+ 和 fontTools（`pip install fonttools`）。
2. 下载完整字体（仓库里不带）：noto-cjk 的 Sans2.004 发布包
   https://github.com/notofonts/noto-cjk/releases/tag/Sans2.004 ，
   下载其中的 `18_NotoSansSC.zip` 并解压，取 `NotoSansSC-Regular.otf`。
3. 在仓库根目录运行：

   ```bash
   python3 fonts/regenerate_subset.py --source /path/to/NotoSansSC-Regular.otf
   ```

   脚本会覆写 `fonts/NotoSansSC-Regular-subset.ttf`（字体族名、文件名都不变，场景无需改动），并自检：任何一条界面文字缺字形都会报错退出。

只想检查现有子集是否还覆盖全部界面文字（比如审查别人的改动时），运行：

```bash
python3 fonts/regenerate_subset.py --verify
```

## 收集规则

- `scenes/*.tscn`：`text`、`level_name`、`theme_line`、`spot_title`、`spot_text` 属性的值，以及 `level_number` 的数字（入场卡标题「第 %d 关 · %s」要用）。以后新增会显示成文字的属性时，把它们加进脚本里的 `SCENE_TEXT_PROPERTIES` / `SCENE_NUMBER_PROPERTIES`。
- `scripts/*.gd`：含 CJK 字符的字符串字面量（如 `far_door.gd` 的结束语、`level_intro.gd` 的标题格式串）。printf 占位符（`%d`、`%s`）不算字符；纯 ASCII 的字面量（节点路径、输入动作名等）不收。
- 窗口标题（`project.godot` 的 `config/name`）由操作系统渲染，不用这份字体，不收。

## 来源与许可

- 来源：Google Fonts 提供的 Noto Sans SC（https://fonts.google.com/noto/specimen/Noto+Sans+SC）。上游是 Noto CJK，发布标签 Sans2.004（https://github.com/notofonts/noto-cjk/releases/tag/Sans2.004）。重新生成用的 `NotoSansSC-Regular.otf` 就取自该发布包的 `18_NotoSansSC.zip`。
- 版权：(c) 2014-2021 Adobe (http://www.adobe.com/)，保留字体名称 Source。
- 许可证：[SIL Open Font License 1.1](OFL.txt)。可以随本项目再分发，不能单独出售字体。字体名称表里的许可证地址是 http://scripts.sil.org/OFL。
- 这份文件删去了界面文字用不到的字形，属于 OFL 下的修改版。保留字体名称是 Source；字体族名仍是 Noto Sans SC，没有改用保留名称。生成脚本把 CFF 轮廓转成 TrueType 轮廓（fontTools cu2qu），与最初手工子集的做法一致。
