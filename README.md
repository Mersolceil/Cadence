# Cadence

[下载 v1.2.1 源码安装包](https://github.com/Mersolceil/Cadence/releases/download/v1.2.1/Cadence-1.2.1.zip) · [版本说明](https://github.com/Mersolceil/Cadence/releases/tag/v1.2.1)

以下说明适用于当前 main 分支。上方 v1.2.1 安装包不含后续维护改动。

macOS 简体全拼方案，适合日常写作、编程和技术笔记。全拼、纠错、个人调频和短语联想在本机运行。遇到难拆的拼音，可以手动向 DeepSeek 查询，保留本地首选词。

| 输入 | 操作 | 结果 |
| --- | --- | --- |
| `tishici` | 空格 | 提示词 |
| `hzijie` | 空格 | 直接 |
| `daima` | 空格，再输入 `she` | 第二候选「审查」 |
| `xiangliangshujuku` | 空格 | 向量数据库 |

## 安装

在 Apple Silicon、macOS 26.4、Swift 6.3.2 上开发。需要 Apple Command Line Tools、网络和当前用户的可写应用目录。没有开发工具时可运行 `xcode-select --install`。无需本地大模型。

1. 从 [Releases](https://github.com/Mersolceil/Cadence/releases) 下载源码安装包并解压。检查脚本后，在该目录运行 `bash install.command`。安装器下载固定版本的鼠须管及雾凇，在本机编译 Cadence.app，首次部署词库需等待片刻。
2. 在菜单栏选择「鼠须管」简体。若未出现，从系统设置 → 键盘 → 文本输入 → 编辑 → ＋ → 简体中文添加鼠须管。首次安装后若部分应用只输出字母，可重新打开应用，必要时保存工作后注销再登录。
3. 用文本编辑试打表中词语。方案名为 Cadence，系统输入源沿用 Squirrel 的名称。已有鼠须管、Rime 数据目录或同名助手时，安装器会停止以保护原有数据。

### 从旧版升级

先备份 `~/Library/Rime` 和 `~/Applications/Cadence.app`。退出助手，将旧助手移到备份目录，在新版源码目录运行 `bash build-app.sh`。将 `profile/` 内的配置和 Lua 文件按相对路径合并到 `~/Library/Rime/`，保留自行修改的设置，然后从鼠须管菜单选择「重新部署」。不要替换整个 Rime 目录，个人词条和学习数据都在里面。

## 输入与外观

打开 `~/Applications/Cadence.app`，在「输入与外观」点选候选词预览选中效果。默认选择「macOS 拼音」，使用 16 点字号和紧凑横排布局。浅色主题参考 [Apple 候选字窗口](https://support.apple.com/zh-hans/guide/chinese-input-method/cim12992/104/mac/26) 示例取色。深色主题使用中性灰底，两种模式均使用亮蓝色选中背景和白字。也可预览六种自选配色、三档字号和序号显隐。点「应用更改」写入对应的 Cadence 配置并请求鼠须管重新部署。实际候选栏随内容收缩，跟随系统深浅色。

## 键盘与个人词库

在「个人词库」把「个人知识库」保存为 `grzsk`，下次只打 `grz` 就能看到补全建议。输入至少三个字母，且前缀只匹配一个自定义词条时才提示。补全保留本地首选，不调用模型。

- 按 ↓ 展开候选，每页最多 20 个。方向键移动，空格选中，Esc 收起。
- 空格提交首选，数字 1–5 选词。回车提交原始编码。短按 Caps Lock 切换 ABC 和中文取决于 macOS 键盘设置。Cadence 不再单独切换英文状态。Shift 不切换输入模式。Cadence 不接管 Control + J、Control + K、Tab、Shift + Tab，也不再用 F4 或 Control + 反引号调出方案菜单。
- 从 Finder 打开 `~/Applications/Cadence.app`，在「个人词库」填入简码和词条即可保存。如未生效，请在鼠须管菜单点「重新部署」。命令行入口为 `Cadence.command`。
- 25 个预设词条在 [cadence_terms.txt](profile/cadence_terms.txt)。11 组本地联想使用上屏词匹配，15 秒内输入匹配的前两个字母即可看到建议。选词调频由 Rime 用户词典处理。
- 个人词库无法读取时，请先恢复备份或检查 UTF-8 编码与文件权限，再点「重新读取」。确认无需恢复旧词条时，可以创建空的 `custom_phrase.txt`；助手不会自动覆盖损坏或缺失的词库。
- 需要删词时编辑 `~/Library/Rime/custom_phrase.txt` 后重新部署。自动学习位于 `rime_ice.userdb`，移动或备份前先退出鼠须管。

## 可选的 DeepSeek 查询

在 Cadence.app 的 DeepSeek 页管理钥匙串密钥。无需快捷键即可在「个人词库」填写拼音并点击「查询一次」。查询按次计费，选择「添加词条」才会保存结果。

候选栏查询默认关闭。需要时在 DeepSeek 页开启开关并点「应用更改」。在中文模式输入 2–64 个小写英文字母，按 **Control + 分号** 即发送一次计费请求。稍后再按同一组合读取结果，拼音未变时不会重复发送。与本地首选不同的建议会显示在第二位，标有 ✦，按 2 选用。若快捷键和其他应用冲突，关闭此开关即可。

请求只包含当前拼音和固定指令，不读取光标周围文字、应用文档或剪贴板。请勿发送敏感内容。使用 [DeepSeek 官方接口](https://api-docs.deepseek.com/quick_start/pricing/)，模型 deepseek-flash，关闭思考，单次最多 48 个输出 tokens，客户端超时 12 秒，不重试。按本机自然日共用 20 次上限，失败也占用次数。供应商可能对超时请求计费，次数限制不保证具体金额。

密钥保存在 macOS 钥匙串，服务名为 `app.cadence.pinyin.deepseek`。命令行入口支持 DEEPSEEK_API_KEY 或临时输入。计数文件位于 `~/Library/Application Support/Cadence/usage.json`，仅含日期和次数。用量记录损坏时，云端查询会暂停，不会自动清零或发送计费请求；请检查文件或恢复有效备份。快捷查询的回复暂存于用户 Rime 目录的隐藏文件，正常读取后清理，未读取的回复由助手约 20 秒后清理。助手按需启动，关闭窗口后退出。

## 开发与验证

- `bash prepare.sh` 下载并校验依赖。用 `bash build-app.sh` 可单独编译并安装助手。
- `bash tests/run.sh` 使用隔离目录中的真实 librime 和替代助手验证拼音、纠错、展开候选、联想及快捷键候选。首次运行需要下载 C 头文件。
- `PYTHONPATH=. /usr/bin/python3 tests/local.py` 使用模拟网络验证请求结构、次数限制和本地加词。上述测试不调用计费接口。
- `/usr/bin/python3 tests/save.py` 通过临时目录和替代重载程序测试图形助手的保存接口与命令行加词。
- 已启用鼠须管简体且处于中文模式时执行 `bash tests/native.sh`。它打开自己的 AppKit 文本框，仅向该窗口的输入上下文发送测试键码，验证「提示词直接」上屏。这会像日常输入一样影响本机词频。
- 卸载时先切回其他输入源，在键盘设置中删除鼠须管。可在助手中点「忘记密钥」，退出两个应用后移走 `~/Applications/Cadence.app`、`~/Library/Input Methods/Squirrel.app`。保留 `~/Library/Rime` 作为个人数据备份。

## 来源与许可

Cadence 的补丁、助手与安装脚本以 [GPL-3.0](LICENSE) 发布，开发使用了 OpenAI Codex。发行包包含本项目源码，不含第三方安装包、密钥和用户词典。

- [Squirrel 1.1.2](https://github.com/rime/squirrel/releases/tag/1.1.2) · GPL-3.0。使用官方签名输入法，安装器核对下载哈希和应用签名。
- [librime](https://github.com/rime/librime) · BSD-3-Clause。通过鼠须管提供中文转换和用户词典能力。
- [雾凇拼音](https://github.com/iDvel/rime-ice/tree/a324536f15d62f0f46315c4ee93f58d01d294342) · GPL-3.0。以独立配置和 Lua 扩展定制，保留上游许可。
- [AIME](https://github.com/zoolapp/aime) 提供可选 AI 与原生管理界面的设计参考。
