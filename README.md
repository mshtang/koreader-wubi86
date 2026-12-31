# KOReader 五笔 86

面向 Kindle 触屏阅读器的离线输入法插件。五笔可以输入单字和词组，忘记拆字时可直接输入单字全拼。编码和四个候选位共用一行。

## 构建和安装

电脑上需要 Python 3.8 或更高版本。构建只用标准库和仓库内的码表，无需联网。

1. 下载或克隆本仓库。在项目根目录运行 `python3 build.py`，Windows 下可运行 `py -3 build.py`。
2. 解压生成的 `Wubi86-KOReader.zip`，将其中整个 `wubi86.koplugin` 目录复制到 Kindle 的 `koreader/plugins/`。升级前先退出 KOReader。
3. 检查 `koreader/plugins/wubi86.koplugin/` 中的 `main.lua` 和 `wubi.sqlite3` 是否在同一层。源码包不包含生成的数据库。
4. 重启 KOReader，在工具菜单中勾选「五笔 86」。卸载时先取消勾选，退出后再删除插件目录。

## 输入

| 操作 | 效果 |
| --- | --- |
| 输入 `wqiy`、`wqvb`、`khlg` | 首选分别为你、你好、中国 |
| 输入 `zhong` | 列出单字拼音候选。ü 用 v 输入 |
| 在非首位输入一个 Z，如 `khzg` | 代替一个未知字根 |
| 点候选或空格 | 提交所选词或当前页首选词。四码和第五码均不会自动上屏 |
| 点编码、按退格 | 分别清空编码、删除最后一码 |
| 短按语言键 | 五笔与英文互切，德语下返回五笔 |
| 长按语言键 | 选择中文 · 五笔 86、English 或 Deutsch |
| 德语键盘长按 a、o、u、s | 输入 ä、ö、ü、ß |

插件在运行时扩展 KOReader 的虚拟键盘。数字和密码输入框沿用原键盘。其他同时修改虚拟键盘的插件可能与本插件冲突。

## 测试

在已安装 KOReader 桌面版、支持图形显示且能从命令行启动 `koreader` 的 Linux 或 WSL 环境运行 `python3 tests/run.py`。

测试会重新打包，在临时配置中安装插件，模拟点按、长按、翻页和布局切换，检查缺字过滤、查词耗时与重启后的布局。日志和截图保存在 `local-output/`。桌面版日常使用时，若输入框未弹出键盘，可在键盘设置中启用「显示虚拟键盘」。

目标设备为 Kindle Paperwhite 第 12 代，KOReader 2026.07.2。桌面回归环境为 Ubuntu 24.04 和 KOReader 2026.07.1。墨水屏刷新和触摸体验需要真机确认。

## 词库来源

五笔数据来自 [Rime 五笔 86](https://github.com/rime/rime-wubi) 的 `wubi86.dict.yaml` 0.7。仓库保留原始码表及其 [作者说明](sources/AUTHORS) 和 [LGPL v3 许可](sources/LICENSE)。安装包中的 AUTHORS 和 LICENSE 对应该词库。

构建脚本核对码表 SHA-256，按词频排序，生成只读 SQLite 词库、前缀补全和通配索引。拼音从 KOReader 自带的 `zh_pinyin_data.lua` 读取。两种输入都过滤 Unicode 第 2、3 平面的字符以减少缺字方框，保留基本区和扩展 A。
