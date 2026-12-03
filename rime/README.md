# 我的 Rime 配置

使用基于 [Rime 中州韵输入引擎](https://rime.im/)的输入法的配置文件夹。

输入方案采用[雾凇拼音](https://github.com/iDvel/rime-ice)。

上游维护的文件保持原样，本地改动全部写在 `*.custom.yaml` 补丁里，
`./install.sh configs` 可整份覆盖上游文件而不丢失自定义配置（详见[上游同步与本地补丁](#上游同步与本地补丁)）。

macOS: 输入法为[鼠须管 - Squirrel](https://github.com/rime/squirrel)。

Android: 输入法为[小企鹅输入法](https://fcitx.cn)，加载 [Rime 插件](https://github.com/fcitx5-android/fcitx5-android)。

Windows: 输入法为[小狼毫 - Weasel](https://github.com/rime/weasel)。

## 功能说明

说明下当前 Rime 配置的提供除拼音输入外的额外功能。

### 输入

- **中英混输**：拼音中直接打英文单词（melt_eng 次翻译器）。
- **大写字母造句**：Shift + 字母输入大写，大写字母参与造句，
  如 `zuogeDNAjiance` → 做个DNA检测、`sanDdayin` → 3D打印。
  词库内置 M1-M4、1G-5G、2D-4D 等词条。
- **超级简拼**：取每字首字母，如 `bjtq` → 北京天气；zh/ch/sh 视为整体，如 `chsh` → 城市。
- **自动纠错**：键位打错自动纠正，如 `hzi` → zhi、`wie` → wei。
- **错音错字提示**：候选词后以 `[拼音]` 注释提示易错音（corrector.lua）。
- **英文自动大写**（autocap_filter.lua）。
- **降低短单词位置**（reduce_english_filter.lua）：
  输入 `rug` 得到「1.如果 2.rug」而非英文置顶。

### 符号与反查

- **v 符号**：`v` 前缀输出符号集（symbols_v.yaml，将默认 `/` 前缀改为了 `v`）。
- **拆字反查**：`uU` 前缀 + 拆字拼音，可打出不会读音的字（radical_pinyin）。
- **辅码**：`` ` `` 引导符配合 search.lua 查词，可切换单字/词语优先。

### Lua 扩展（输入触发词后候选输出）

| 触发词 | 输出 |
| --- | --- |
| `rq` / `sj` / `xq` | 日期 / 时间 / 星期 |
| `dt` / `ts` | ISO 8601 时间 / 时间戳 |
| `rqzh` / `rqen` | 中文日期 / 英文日期 |
| `nl` 或 `N+公历日期` | 农历 / 公历转农历 |
| `uuid` | 随机 UUID |
| `U+码点` | Unicode 字符，如 `U41` → A |
| `R+数字` | 数字、金额大写，如 `R1024` → 壹仟零贰拾肆 |
| `cC+表达式` | 计算器，如 `c1+2*3` |

### 开关

| 开关 | 快捷键 | 状态 |
| --- | --- | --- |
| 中英标点 | `Ctrl+Shift+3` | 已启用 |
| 简/繁切换 | `Ctrl+Shift+4` | 已启用 |
| 中/英切换 | `Ctrl+Shift+2` | 默认注释，由 fcitx5 的 Ctrl+Space 管理 |
| 半角/全角 | `Ctrl+Shift+5` | 默认注释，通过 fcitx5 托盘菜单切换 |
| 💀/😄 emoji | 无 | 无快捷键，通过 fcitx5 托盘菜单切换 |

默认开关状态：简体、😄 emoji 开、中英标点、半角。

### 编辑键

- 回车：上屏原始输入；Ctrl+回车：上屏转换后文本
- Ctrl+退格：删除一个音节；Ctrl+Delete：删除/降权候选项
- 辅码引导符 `` ` ``（key_binder/search）

### Linux 部署

`rime/install.sh fcitx5`（仅显式传入 `fcitx5` 参数时执行，需 Debian/Ubuntu 且有 GUI 环境）：

- 安装 `fcitx5 + fcitx5-rime`，写入输入法环境变量
- 将 rime 配置部署到 `~/.local/share/fcitx5/rime` 并用 `rime_deployer` 编译
- fcitx5 配置与主题以符号链接（`ln -sfn`）方式接入，来源为仓库 `fcitx5/` 目录
- 其他子命令：`dicts [cn|en]`（更新词库）、`configs`（同步上游配置）、
  `custom_phrase`、`export`、`all`（默认）

### 上游同步与本地补丁

三类文件分开管理，避免每次同步上游都要手工合并：

1. **上游托管**（`./install.sh configs` 直接覆盖，不要手改）：
   `default.yaml`、`rime_ice.schema.yaml`、`melt_eng.schema.yaml`、
   `radical_pinyin.schema.yaml`、`radical_pinyin.dict.yaml`、`t9.schema.yaml`、
   `symbols_caps_v.yaml`、`lua/`、`opencc/`。
2. **本地补丁**（本地偏好只写在这里）：
   - `default.custom.yaml`：候选数、方案列表、方案选单快捷键、反引号、Emacs 编辑键
   - `rime_ice.custom.yaml`：关闭动态词频（用户词典）
   - `t9.custom.yaml`：同上（方案之间不继承补丁）
3. **本地独占**（上游没有或已完全改写，同步时不覆盖）：
  `squirrel.yaml`、`weasel.yaml`（Catppuccin 主题与字体）、
  `symbols_v.yaml`（自定义 v 符号集，上游更新时手工合并，见下）、
  `rime_ice.dict.yaml` / `melt_eng.dict.yaml`（只多了自定义词库的 import 行）、
   `cn_dicts/{custom,ext}`、`en_dicts/en_custom`、`custom_phrase.txt`。

补丁语法是 Rime 自带的 `patch:`，列表用 `key/+` 追加、`key/-` 删除。
同步后重新编译即可：`./install.sh configs && ./install.sh fcitx5`。

带本地改动的上游文件（`symbols_v.yaml`、`rime_ice.dict.yaml`、`melt_eng.dict.yaml`）
不会被覆盖：`configs` 会把上游版本放进 `sync/`（已 gitignore）并提示差异行数，
对比后手工合并即可。

```sh
diff -u sync/symbols_v.yaml symbols_v.yaml   # 看上游改了什么
```

直连 GitHub 慢时可以走代理（`curl` 会自动读取代理环境变量）：

```sh
ALL_PROXY=socks5h://127.0.0.1:1085 ./install.sh configs
```

## 主要配置

目前就用全拼，删除双拼以及拆字相关的配置。
拆字很酷，但不习惯，生僻字百度一下，还可以问 AI 😄。

精简了一些用不到的配置。

### 字体与主题

使用 [LXGW WenKai](https://github.com/lxgw/LxgwWenKai) 字体，打字时感觉一下就文艺起来了。

主题为 [Catppuccin](https://github.com/catppuccin/squirrel)，不知咋的，这款主题 22 年发现的，很戳我，
然后发现这个项目适配各种了软件，当发现软件能配置主题时，
就想着去项目主页搜一搜看有没有适配。

### 完全禁用用户词典

在 `rime_ice.custom.yaml` 与 `t9.custom.yaml` 中设置 `translator/enable_user_dict: false`，
不生成也不再读取 `*.userdb`，候选顺序固定。

因为个人输入习惯的原因，有时莫名奇妙就打完拼音就直接空格了，如果启用用户词典的话，
词频会动态调整，有时就会输错了。而对于不在首选项的字，大概率是退格重新打再选一次。
虽然有点耗时，但根据个人习惯来看，日常使用中常用词就那么一些，打多了记住哪个字在第几个，
实在生僻的字输出的频率很低，到时再翻页找就行了。可能是以前微软标准输入法的症吧。

### 词库取舍

对于中文词库：

- custom: 自己添加的词组，不想放 custom_phrase 里，没权重也就没放 ext 中了。
- 8105: [保持原样](https://raw.githubusercontent.com/iDvel/rime-ice/refs/heads/main/cn_dicts/8105.dict.yaml)
- base: [保持原样](https://raw.githubusercontent.com/iDvel/rime-ice/refs/heads/main/cn_dicts/base.dict.yaml)
- others: [保持原样](https://raw.githubusercontent.com/iDvel/rime-ice/refs/heads/main/cn_dicts/others.dict.yaml)
- ext: 计算机科学相关的词库，取自搜狗词库并去重

其他词库一律舍弃。

对于英文词库：

- cn_en.txt: [保持原样](https://raw.githubusercontent.com/iDvel/rime-ice/refs/heads/main/en_dicts/cn_en.txt)
- en: [保持原样](https://raw.githubusercontent.com/iDvel/rime-ice/refs/heads/main/en_dicts/en.dict.yaml)
- en_ext: [保持原样](https://raw.githubusercontent.com/iDvel/rime-ice/refs/heads/main/en_dicts/en_ext.dict.yaml)

### 快捷键

启用 Emacs 风格的快捷键，又配置 `Ctrl-g` `Ctrl-[` 为 `escape` 键。

### `custom_phrase.txt`

自定义短语，包含个人信息，使用 `git-crypt` 加密。

可为方案增加一些要置顶的词汇及短语，
例如邮箱、手机号、常用短语等等。编码可以随便起，不限于拼音。
可以增加自己的 .txt 文件，并在方案的 custom_phrase/user_dict
指定为自己的文件。

以 Tab 分割：`词汇<Tab>编码<Tab>权重`

这个文件内的字词会占据最高权重（即排在候选项的最前面，
因为指定了权重 custom_phrase/initial_quality）。
但不与其他翻译器互相造词，如果使用了完整编码，
那么这个字或词将无法参与造词，即自造词无法被记住。
所以只建议固定非完整拼音的编码，
如果需求是置顶指定拼音的候选项，请参考方案中的 pin_cand_filter 。

```txt
# Rime table
# coding: utf-8
#@/db_name      custom_phrase.txt
#@/db_type      tabledb
#
#
# version: "2025-12-04"
#
# no comment

Rime    rime    4
鼠须管  rime    3
https://rime.im/        rime    2
Squirrel        rime    1
```
