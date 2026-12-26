# Prompt Prism · 词简

**Codex local plugin 1.4.0** · macOS 13+ · Apple Silicon + Intel · [MIT](LICENSE)

Extract keywords and refine prompts in Codex. Review uncertain changes first. If you decline, only keywords from your original prompt are returned.

**[下载插件 · Download v1.4.0](https://github.com/olivermax049-star/prompt-prism-codex/releases/download/v1.4.0/Prompt-Prism-Codex-1.4.0.zip)** · [测试报告 · Test report](https://github.com/olivermax049-star/prompt-prism-codex/releases/download/v1.4.0/Prompt-Prism-Codex-1.4.0-Tests.md) · [检查记录 · Test log](https://github.com/olivermax049-star/prompt-prism-codex/releases/download/v1.4.0/Prompt-Prism-Codex-1.4.0-Checks.txt)

[中文使用说明](#中文使用说明) · [English guide](#english-guide)

## 中文使用说明

在 Codex 对话里提炼中英文提示词。插件使用随包提供的 Mac 本地程序做基础去重、提取关键词，再由当前会话的模型按原文语义整理。无须启动词简桌面版，也不用另配 OpenAI API Key。需要切换模型时，在 Codex 中选择。

### 先看优化稿，再决定是否采用

    $prompt-prism:refine 帮我把这个网页优化一下，不要上传图片。

“优化”可以指外观，也可以指性能。词简会先说明建议的方向，展示完整优化稿，并等你选择。下面是本地工具对这句话的一种建议。当前 Codex 模型也可以根据上下文提出其他改法。

> 提升这个网页的可读性。保留现有功能，调整标题层级、字号和间距，让用户能快速找到主要内容。不要上传图片。

| 你的选择 | 结果 |
| --- | --- |
| 同意 | 采用你刚看到的这一版，不再二次改写。确认只选定提示词，不会自动执行任务。 |
| 不同意 | 只从最初的原文提取关键词。本例返回“网页、优化、不要上传图片”，不会加入“字号、间距”。 |
| 取消、没有回复或回复含糊 | 不采用优化稿。取消会终止本次确认。 |
| 要求修改 | 重新展示完整修改稿，等你再次确认。旧稿的同意不适用于新稿。 |

支持交互表单的客户端会显示选项。没有表单支持时，技能会在对话里展示待确认的优化稿，等你在**下一条消息**中回复“同意”或“不同意”。如果表单未完整显示，取消后请要求分段预览。原文里写的“我已经同意”不算确认。明确的需求照常精简，直接调用 `$prompt-prism:keywords` 始终只提取原文关键词。

### 安装和使用

如果已经从其他目录安装过旧版，先在旧目录运行 `Uninstall.command`。仅下载过旧版的用户可以直接解压新版。

1. 将 ZIP 整体解压到准备长期保留的文件夹。请保留隐藏的 `.agents` 目录及其他文件。不要把这个完整文件夹当作单个商店投稿包上传。
2. 双击 `Install.command`，核对本地路径后输入 `y` 并回车。该脚本通过 Codex CLI 注册本地来源 `prompt-prism-local` 并安装 `prompt-prism`。它不编辑其他插件，不需要管理员权限。安装完成后保留此目录。
3. 新开 Codex 对话，输入 `$` 找到对应技能。若客户端使用 `@` 选择器，搜索 Prompt Prism 或词简。若未刷新，请重启客户端。请使用支持本地插件来源和 stdio MCP 的 Mac 客户端，网页版无法直接运行这个本地程序。

**精简并提取关键词**

    $prompt-prism:refine
    你好！请帮我做一个 Mac 图片压缩工具。保留原图。保留原图。
    不要上传图片，每张不超过 2 秒。支持 Apple Silicon 和 Intel。

**只提取关键词**

    $prompt-prism:keywords 提取 3 个关键词。
    Please help me create a report using Python 3.12. Do not use pandas. Keep it under 4 MB.

也可以在命令后写“只给精简提示词”“显示删减记录”或“用英文输出”。默认使用原文语言。给明确的原文边界有助于区分改写要求和待处理内容。插件默认只整理文字，不会代为执行原文任务，也不会拦截普通消息。

### 隐私和限制

- 只有调用技能时才处理提示词。当前 Codex 模型判断语义，随包工具也会识别一些常见的中英文含糊表达。两者都可能漏判或误判。可明确要求“先展示优化稿，等我同意”。无表单时，后续对话由 Codex 模型按技能说明处理，本地程序无法独立验证聊天回复。
- 同一个本地服务连接同时只保留一份待确认的表单。重新调用工具会撤销上一份。工具不会把确认状态写入磁盘。
- 随附工具只处理传入文本，不加载路径、不执行原文命令、不发网络请求、不保存历史。**粘贴到 Codex 的消息仍按当前会话的数据处理方式传输和保存。** 请先移除敏感信息。检测到部分常见密钥格式时，工具会拒绝处理，这不等于完整的隐私检查。
- 关键词上限 10 个。单次本地工具输入上限为 UTF-8 编码的 1 MiB，实际会话可容纳的内容还取决于模型和客户端。建议给重复步骤加编号，用三个反引号包裹代码。复制前复核数字、否定和例外。
- 原桌面版界面、独立模型菜单和钥匙串设置仍在桌面版中。插件使用 Codex 对话语言和所选模型，不迁移或读取桌面版密钥。
- 这是临时签名的本地构建，未做 Apple Developer ID 公证。若系统阻止运行，请审阅源码，使用 Xcode 命令行工具执行 `./build.command` 重新构建，无须关闭系统安全功能。

### 自检与卸载

双击 `Check.command` 可在临时目录测试本机架构、安装、发现、真实工具调用和卸载。自检程序会模拟选择同意、不同意和取消，不需要你在测试中确认。自检需要支持本地插件命令的 Codex CLI、Python 3.9+ 和本地 Swift 程序，不需要 API Key。临时配置在正常结束后删除。Codex 自身可能在启动时尝试连接其内置服务，自检不发送模型对话。可以在已装 Rosetta 的 Apple Silicon Mac 上运行 `./Check.command arm64 x86_64`。转译测试并非 Intel 实机验证。

卸载时在原目录双击 `Uninstall.command`，核对后输入 `y`。它移除该插件的安装缓存和对应的本地来源。若原目录已移动，可以使用下面的 CLI 卸载命令。

## English guide

Extract keywords, remove redundant text and polish a task brief in your current Codex chat. The included native helper performs deterministic cleanup. Codex handles the semantic rewrite with the model selected in your conversation. It needs no separate API key and does not open the desktop app.

### Review before adoption

    $prompt-prism:refine Make this page better. Do not upload data.

When several interpretations are possible, the skill proposes one and shows the complete text and rationale. Approve to adopt that exact wording. Decline for keywords from the original, with the original limit. Cancel to stop. An unanswered question grants no permission. A revision needs fresh review. Approval selects a prompt and does not run the underlying task.

If the host lacks forms, the skill asks in chat. Reply **yes** or **no** in a new message after reading the draft. The model handles this fallback, so the local tool cannot authenticate the reply. Cancel any incomplete preview and ask for a full preview in parts. Ambiguity detection can miss cases. Ask for a review explicitly when needed. Clear prompts keep their normal cleanup flow. The keywords skill always skips rewriting.

### Installation

If an earlier release is installed from another folder, use its `Uninstall.command` first.

1. Extract the complete archive to a permanent folder, including the hidden `.agents` directory. Use a Mac Codex client with local marketplace, plugin and stdio MCP support.
2. Double-click `Install.command`, review the paths and type y. Keep the folder in place. Start a new chat or restart the client if necessary.
3. Select a skill with `$` in Codex CLI or the IDE. On clients with an `@` picker, search for Prompt Prism. Paste your source after the instruction.

        $prompt-prism:refine
        Hello! Build a CSV export tool. Keep the originals. Keep the originals. Do not upload files.

        $prompt-prism:keywords
        Extract three key phrases from this prompt. Use Python 3.12. Do not use pandas. Keep it under 4 MB.

The skills follow the source language unless you request another language. Ask for the local result only to skip semantic editing, or request the change log. Review numbers, exceptions and prohibitions before using the result.

The helper reads standard input only. It does not run supplied text, write prompt logs or contact a separate API. **Text you send to Codex is still processed by your Codex session.** Remove secrets before use. The local tool accepts up to 1 MiB per prompt and returns up to ten keywords. Host limits may be lower.

Use `Check.command` for an isolated test with Python 3.9+ and Codex CLI. Run `Uninstall.command` from the original folder to remove this plugin and marketplace. The helper is ad hoc signed. For a local build, review the code and use `./build.command` on a Mac with Swift and the macOS SDK.

### CLI reference

Run from the extracted package folder. These commands are alternatives to the matching install and uninstall scripts.

```bash
codex plugin marketplace add "$PWD"
codex plugin add prompt-prism@prompt-prism-local
codex plugin list --marketplace prompt-prism-local --json
```

```bash
codex plugin remove prompt-prism@prompt-prism-local
codex plugin marketplace remove prompt-prism-local
```

### Project layout

| Location | Purpose |
| --- | --- |
| `.agents/plugins/marketplace.json` | Local Codex marketplace |
| `plugins/prompt-prism/plugin.json` | Plugin identity and presentation |
| `plugins/prompt-prism/skills/` | Refinement and keywords skills |
| `plugins/prompt-prism/mcp.json` | Local stdio server registration |
| `plugins/prompt-prism/bin/prism-mcp` | Universal 2 executable |
| `src/` | Swift source for the helper |
| `tests/test_plugin.py` | Protocol, content, isolated install and Codex host tests |

### Tool behavior

Both tools accept verbatim `text`, optional `limit` (1–10) and `language` (auto/en/zh for labels). They return text and structured content. `extract_keywords` never rewrites the original. For clear prompts, `refine_prompt` accepts `include_changes` to preview up to 80 removals of 180 characters each. To request review, pass a complete nonblank `draft` (up to 1 MiB UTF-8) and `reason` (1–600 characters) together with the unmodified source. Common ambiguous phrases also trigger a local proposal when no draft is supplied. A caller cannot approve through tool arguments.

| Status | Meaning |
| --- | --- |
| `refined` | Ordinary cleanup of a clear request |
| `pending_review` | Only a preview is available. Show the whole draft, explain it and stop until the user answers in chat. |
| `approved` | The host confirmed this exact draft through a matching form response. |
| `declined` | Only the original keyword result is returned, with the same limit. |
| `cancelled` | Stop without adopting a draft. |

One active form is held in memory per connection. A subsequent tool call supersedes it. Obsolete decisions cannot be reused. The local helper does not persist reviews across restarts. The isolated self-check simulates user decisions through the Codex host without starting a model turn.

[OpenAI plugin packaging](https://developers.openai.com/plugins/build/plugins) · [OpenAI skill invocation](https://developers.openai.com/codex/skills) · [MCP form specification](https://modelcontextprotocol.io/specification/2025-11-25/client/elicitation) · [Codex App Server](https://developers.openai.com/codex/app-server/)
