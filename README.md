# Cadence

为 macOS 全拼用户定制的鼠须管方案，重点优化 AI 工具、代码和知识管理中的中英混输。系统输入源显示为「鼠须管」或 Squirrel，方案名为「Cadence」。本仓库使用 GPL-3.0，依赖按上游各自许可分发。

## 开始使用

已安装的用户直接在菜单栏输入法列表选择「鼠须管 · 简体」。如果没有，打开系统设置 → 键盘 → 文本输入 → 编辑 → ＋，在简体中文中找「鼠须管」或 Squirrel。第一次没有出现时，可在保存工作后注销并重新登录。切回系统拼音随时可用。

| 操作 | 效果 |
| --- | --- |
| 全拼后按空格或数字 1–5 | 选词，普通拼音按本地用户词典调频 |
| 中文模式打英文后回车 | 直接提交原始编码 |
| 单按左 Shift | 切换中英文，有未完成拼音时会提交原码 |
| 组词中轻按右 Shift | 临时英文，提交后回中文 |
| 输入 github 后按空格，再输入 ca | 第二位出现「仓库」 |
| 打开 ~/Applications/Cadence.app 或双击 Cadence.command | 例如输入 mykb，再输入 我的知识库，保存本地简码 |

## 输入和数据边界

- 雾凇处理整句、常见错拼和英文。额外的 88 个固定词条在 profile/cadence_terms.txt，固定短语有较高优先级，可能挤掉同码汉字。个人词库独立于项目，存放于 ~/Library/Rime/custom_phrase.txt，自动学习在 rime_ice.userdb。请不要把整个运行目录提交到 GitHub。
- lua/cadence_next.lua 使用 21 组预设关联。当前会话上屏词匹配时保留对应建议，15 秒内输入至少两个匹配字母才提示，输入不匹配即失效。没有读取其他应用正文，也没有跨文档语义预测。
- 普通按键不调用模型。打开 Cadence.app，输入拼音和自己的 DeepSeek API Key。只在点击「发送拼音查询一次」时发送该编码和固定指令至 https://api.deepseek.com/chat/completions 。使用 deepseek-flash，关闭思考，最多 64 个字母，输出上限 48 tokens，客户端超时 12 秒，不重试。检查建议后手动保存。每次点击可能计费，金额取决于[官方价格](https://api-docs.deepseek.com/quick_start/pricing/)，超时也可能计费。
- 可选择把密钥存入钥匙串，服务名为 app.cadence.pinyin.deepseek。CLI 通过 DEEPSEEK_API_KEY 或临时输入读取密钥，输入 SEND 后查询。两个入口共用每日 20 次限制，按本地日期计算，失败也占次数。~/Library/Application Support/Cadence/usage.json 只保存日期和次数。关闭窗口退出助手。没有本地大模型或后台推理服务。
- 需要删词时编辑 custom_phrase.txt 后用鼠须管菜单重新部署。重置自动学习前切回系统拼音，退出鼠须管进程，备份并移走 rime_ice.userdb。卸载时从键盘列表移除鼠须管，退出进程后移走 ~/Library/Input Methods/Squirrel.app，保留 ~/Library/Rime 备份。卸载加词应用前可点「忘记密钥」，再移走 ~/Applications/Cadence.app。

## 开发与安装

需要 macOS 和 Xcode Command Line Tools。用 bash build-app.sh 单独构建并安装加词应用。新机器首次安装输入法执行 ./install.command，下载固定版依赖并安装到当前用户。检测到已有 Rime 或鼠须管会停止。若注册后系统尚未启用，请按上文从键盘设置添加，无需重装。修改 profile 后只复制改动文件到 ~/Library/Rime 对应位置，再重新部署。不要覆盖个人词库。

本地开发时依次运行 bash prepare.sh 和 bash tests/run.sh。后者只在 .work/config 中构建和测试，不接触真实用户词典。用 PYTHONPATH=. /usr/bin/python3 tests/local.py 检查加词和模拟请求。首次构建需联网下载依赖和测试头文件。

## 上游选择

- [Squirrel 1.1.2](https://github.com/rime/squirrel/tree/1.1.2) 使用原版签名应用。参考 sources/Main.swift 和 InputSource.swift，用当前用户路径注册输入源。
- [librime](https://github.com/rime/librime/blob/master/src/rime/gear/script_translator.cc) 的 ScriptTranslator 处理整句和用户词频，测试直接载入鼠须管所带的引擎。
- [雾凇拼音](https://github.com/iDvel/rime-ice/tree/a324536f15d62f0f46315c4ee93f58d01d294342) 使用独立 custom.yaml 补丁，保留上游码表和纠错规则，个人示例短语不导入。
- [AIME](https://github.com/zoolapp/aime) 提供可选 AI 交互思路。也比较了 [万象](https://github.com/amzxyz/rime-wanxiang) 与 [Fcitx5 macOS](https://github.com/fcitx/fcitx5-macos)，首版只维护一套全拼框架。
