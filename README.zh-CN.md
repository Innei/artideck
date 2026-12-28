<p align="center">
  <img src="assets/logo/artideck-wordmark-light.svg#gh-light-mode-only" width="240" alt="Artideck">
  <img src="assets/logo/artideck-wordmark-dark.svg#gh-dark-mode-only" width="240" alt="Artideck">
</p>

<h1 align="center">Artideck — 给编程 Agent 的可视化 Artifact，你来挑，它来做。</h1>

<p align="center"><i>原名 Ryugi（流儀）</i></p>

<p align="center"><a href="README.md">English</a> · <b>简体中文</b></p>

https://github.com/user-attachments/assets/9647c8c1-faf3-4c53-b816-9d1ed88f68d9

让编程 Agent 做一个界面或方案取舍，通常你会收到三段文字，分别描述三种布局。你得一边读一边脑补它们长什么样，再打字回复「选第二个，把重试按钮挪到上面」。

用了 Artideck，Agent 会直接把它们画出来。方案画板、设计文档、架构白板、可调调试台、数据表格、实时报告与验收页，全部以普通文件留在你的项目里并在本地浏览器实时打开。你在作品上或运行中的 `localhost` 页面上直接挑选、批注，Agent 照着实现。本地搭配任意编程 Agent 永久免费，无需账号。

直接把下面这段指令发给你的编程 Agent，它会先问清你的选择再动手安装：

```text
请从 https://github.com/Innei/artideck 安装 Artideck。按照 README.zh-CN.md 中「让 AI Agent 帮你安装」的步骤操作，在运行任何命令前先问我想要哪种安装方式。
```

或手动运行 CLI 安装器：

```bash
npx artideck install
```

<p align="center"><sub>支持 <a href="https://artideck.dev/for/claude-code">Claude Code</a> · <a href="https://artideck.dev/for/codex">Codex</a> · <a href="https://artideck.dev/for/cursor">Cursor</a> · <a href="https://artideck.dev/for/gemini-cli">Gemini CLI</a> · <a href="https://artideck.dev/for/opencode">OpenCode</a> · <a href="https://artideck.dev/for/copilot-cli">Copilot CLI</a> · Pi · OMP · <a href="https://artideck.dev/for/antigravity">Antigravity</a> · Kimi Code · Qwen Code · Devin · Droid · Hermes · Muse · DeepSeek Harness · ZCode</sub></p>

<p align="center">
  <a href="docs/install.md">支持的 Agent 工具</a> · <a href="docs/artifacts-cli.md">CLI</a> · <a href="docs/workflow.md">完整流程</a> · <a href="docs/integrations.md">接入其他应用</a> · <a href="https://artideck.dev/vs/claude-artifacts">对比 Claude Artifacts</a> · <a href="https://artideck.dev">Artideck Cloud</a> · <a href="https://discord.gg/gfurvXWtx">Discord</a>
</p>

## 核心闭环：挑选、批注、验收

Artideck 把来回拉扯的文字提示词，变成一套落在项目文件上的可视化评审闭环。

### 1. 并排挑方向 — [画板（Artboard）](https://artideck.dev/formats/artboard)

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/artboard-dark.webp">
  <img src="docs/images/artboard-light.webp" alt="Artideck 画板并排展示三套 Webhook 投递重试交互方案：A 行内操作菜单、B 侧滑重试抽屉（标有推荐及便签说明理由）、C 死信队列标签页，底部带有轮次提交栏">
</picture>

当一个界面或流程不止一种做法时，Agent 会把每个方案并排画出来，标出推荐项并贴一张便签写明理由。你在每组里点选方案、在卡片任意位置钉批注，点 **Submit** 就能把整轮决定送回给 Agent。

### 2. 行内定取舍 — [文档（Document）](https://artideck.dev/formats/document)

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/document-dark.webp">
  <img src="docs/images/document-light.webp" alt="Webhook 投递重试设计文档：包含已锁定的行内提问与 Agent 备注、指向选定画板和白板的实时引用，以及高亮句子旁展开的批注对话">
</picture>

面对架构、规格和权衡取舍，Agent 把待决问题直接嵌在正文里，并附上相关画板和白板的实时链接。你可以在原地回答问题、选中任意句子发起页边批注，或者直接改正文——你和 Agent 的修改会实时合并。

### 3. 对版做验收 — [验证（Verify）](https://artideck.dev/formats/verify)

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/verify-dark.webp">
  <img src="docs/images/verify-light.webp" alt="Artideck 对比验收分组：左侧为定稿的 q1-b 侧滑重试抽屉设计，右侧为实际运行在 localhost:5199 的构建截图，顶部带有 Awaiting review、Pass 与 Reject 按钮">
</picture>

代码写完后，实际跑出来的页面直接摆在你批准的设计旁边，对版就点通过，不对就打回写明差在哪里。截图看不出来的部分——测试运行结果、接口返回、指标检查以及尚未验证的项——会放进 **验证报告（Verify report）**，原始输出一键展开，逐条通过、打回或豁免。

### 你的反馈怎么回到 Agent 手里

选择、批注、文本修改和验收结论都会和作品保存在一起，Agent 读到的是你确切选了什么、指在哪个元素上：

- **自动实时回传**：**Claude Code**、**Codex**（在 `/hooks` 信任 Artideck hooks 后）、**Antigravity**、**Pi**、**OMP** 和 **DeepSeek Harness** 会自动收到你的提交与批注，原地修改、在评论下回复并实时刷新页面。
- **按需读取**：**Cursor**、**Gemini CLI**、**OpenCode**、**Copilot CLI** 等其他工具会在你开口时读取（例如发一句「读一下我在重试画板上的评论」）。

## 九种作品格式一览

看图比读字更快的时候，或者你直接开口要的时候，Agent 会挑最合适的一种格式来写。

| 格式 | 适用场景 | 你的交互方式 | 文档 |
| --- | --- | --- | --- |
| **Artboard（画板）** | 对比界面布局、状态或交互流程 | 分组点选、钉批注、整轮提交 | [Artboard](https://artideck.dev/formats/artboard) |
| **Document（文档）** | 架构设计、Spec、方案权衡与评审 | 行内作答、划句批注、协同编辑 | [Document](https://artideck.dev/formats/document) |
| **Whiteboard（白板）** | 系统结构、数据流与模块边界还在塑形 | 随手画图、圈选提问、原地回复 | [Whiteboard](https://artideck.dev/formats/whiteboard) |
| **HTML** | 精调单个组件、退避曲线、字号体系或动效 | 拖动实时控件，Agent 重写不丢参数 | [HTML](https://artideck.dev/formats/html) |
| **Slides（幻灯片）** | 技术分享、设计评审与团队汇报 | 点选改字、全屏放映与演讲者备注 | [Slides](https://artideck.dev/formats/slides) |
| **Report（报告）** | 实时指标、基准测试与仓库数据面板 | 滑块/开关切片、针对数据点批注 | [Report](https://artideck.dev/formats/report) |
| **Table（表格）** | Issue 分诊、评测记录与发版清单 | 编辑类型化单元格与状态，汇总实时重算 | [Table](https://artideck.dev/formats/table) |
| **Storyboard（分镜）** | 产品宣传片、功能演示与教程视频 | 审脚本、多轨时间轴精剪、导出 MP4 | [Storyboard](https://artideck.dev/formats/storyboard) |
| **Verify（验收）** | 上线前对版验收成品页面与命令输出 | 逐项通过、打回或豁免页面与声明 | [Verify](https://artideck.dev/formats/verify) |

<details>
<summary>展开查看其余六种格式截图（Whiteboard · HTML · Slides · Report · Table · Storyboard）</summary>

<br>

#### [白板（Whiteboard）](https://artideck.dev/formats/whiteboard) — 和 Agent 同画布梳理架构与流向

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/whiteboard-dark.webp">
  <img src="docs/images/whiteboard-light.webp" alt="Artideck 白板展示 Webhook 投递管道与指数退避重试环路，附有用户画框提问「Rate limit per tenant?」及 Claude 的回复">
</picture>

#### [HTML](https://artideck.dev/formats/html) — 参数在 Agent 重写后依然保留的单页调试台

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/html-dark.webp">
  <img src="docs/images/html-light.webp" alt="Webhook 退避与抖动 HTML 调试台，通过基础延迟、倍数、最大尝试次数与抖动滑块实时更新对数坐标延迟柱状图">
</picture>

#### [幻灯片（Slides）](https://artideck.dev/formats/slides) — 浅/深主题自适应的全屏与演讲者模式

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/slides-dark.webp">
  <img src="docs/images/slides-light.webp" alt="Q4 Webhook 可靠性复盘六页幻灯片，主舞台展示第 2 页结论，底部带缩略图胶片条，顶部有全屏放映与演讲者模式按钮">
</picture>

#### [报告（Report）](https://artideck.dev/formats/report) — 本机脚本驱动的实时数据面板

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/report-dark.webp">
  <img src="docs/images/report-light.webp" alt="Webhook 投递可靠性实时报告，含四张 KPI 指标卡、14 天窗口滑块以及自动恢复重试与死信事件对比折线图">
</picture>

#### [表格（Table）](https://artideck.dev/formats/table) — 类型化记录（`columns.json` + `rows.jsonl`）与实时合计

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/table-dark.webp">
  <img src="docs/images/table-light.webp" alt="Sprint 14 Webhook 故障分诊表，展示八条记录及分类、影响程度与决策标签列，底部实时合计 Sum 7,872">
</picture>

#### [分镜（Storyboard）](https://artideck.dev/formats/storyboard) — 多轨产品视频编辑器与 MP4 导出

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/storyboard-dark.webp">
  <img src="docs/images/storyboard-light.webp" alt="Artideck 分镜编辑器：左侧为十镜头列表，中间监视器带字幕预览当前画面，右侧为属性检查器，下方为字幕、叠加层、画面、旁白、配乐与音效多轨时间轴">
</picture>

</details>

## 直接标注运行中的应用（浏览器扩展）

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/extension-dark.webp">
  <img src="docs/images/extension-light.webp" alt="Artideck 浏览器扩展运行在本地 localhost Webhook 投递应用中，高亮 502 Bad Gateway 标签并弹出绑定到 RetryDrawer.tsx:18 的批注框">
</picture>

Artideck 不只用于开发前的原型挑选。装上浏览器扩展后，可以直接在运行中的 `localhost` 开发页面上批注：

```bash
adeck extension install
```

点击页面上的任意元素、框选一块区域或直接涂鸦标注，扩展会自动附带选择器、局部截图、最近控制台报错以及精确的 React 源码行号（如 `RetryDrawer.tsx:18`），把评论直接送回当前项目的编程 Agent。启动本地开发服时执行一次 `adeck preview open --url http://localhost:5173`，扩展就会自动绑定当前项目，无需手动挑选 Agent。

## 本地作品库、Artideck Cloud 与 iOS

**Artideck 本地搭配任意编程 Agent 永久免费，无需注册账号。** 所有作品都以普通文件保存在你的本机，由同一个本地服务统一托管：

```bash
npx artideck
```

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/library-dark.webp">
  <img src="docs/images/library-light.webp" alt="Artideck v2.3 本地作品库列出 webhook-retries 项目的全部八份作品，包含类型筛选、实时缩略图与 Local only 状态">
</picture>

一个本地服务即可浏览本机所有项目的全部作品，支持按类型筛选、缩略图预览和 `⌘K` 全局跳转。重启之后链接照样有效，也不依赖正在运行的 Agent 会话。

### 可选 Artideck Cloud 与原生 iOS 端

当你需要持久分享链接（`adeck publish`）、团队协作评审，或离开电脑时在手机上实时跟进 Agent 进展，可以按需连接 [Artideck Cloud](https://artideck.dev) 并配合原生 iOS 应用（源码位于本仓库 [`ios/`](ios/)）：

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/cloud-ios-dark.webp">
  <img src="docs/images/cloud-ios-light.webp" alt="MacBook Pro 本地 Artideck 画板与原生 Artideck iOS 应用实时中继联动，手机端显示 Live · MacBook Pro、推荐的重试抽屉方案与原生 Choose this 选定按钮">
</picture>

只要本机服务在运行，手机端就能通过实时中继（`Live · MacBook Pro`）同步看到最新更新，在 iOS 上直接挑选方案或发回批注，反馈实时回到电脑上的 Agent。

## 仅作品，还是完整流程

安装时会让你二选一：

- **仅作品**（`--mode artifacts`）：九种作品格式、浏览器扩展与批注回传闭环，不改变 Agent 原有的规划和写代码方式。发一句「给我画三个重试抽屉布局方向」，画板就会打开。
- **完整流程**（`--mode full`）：在作品之上再装一套从想法到验收落地的工程流程技能（`brainstorming`、`design-system`、`interface-craft`、`executing-specs`、`verifying`、`using-git-worktrees`）。

```mermaid
flowchart LR
  I[想法] --> B[头脑风暴] --> A[作品] --> S[Spec] --> T[实现] --> V[验收] --> L[合入]
```

在完整流程里，Agent 会按任务体量决定流程轻重：画板选中的方案直接实现，确有必要才写 Spec，测试与关键决策可跨上下文压缩留存，合入前完成实证验收。完整技能说明见 [docs/workflow.md](docs/workflow.md)。

随时可切换模式：

```bash
adeck install --mode full --harness claude-code,codex   # 或 --mode artifacts
```

## 安装、支持的 Agent 工具与接入其他应用

主推方式是直接把页首的安装指令粘贴给你的编程 Agent（见下方 [让 AI Agent 帮你安装](#让-ai-agent-帮你安装)）。如果你想手动通过 CLI 安装，需要 **Node.js 20.12 或更高版本**：

```bash
npx artideck install                                   # 交互式安装向导
npx artideck install --mode artifacts --harness none   # 仅安装常驻 adeck 命令
adeck                                                  # 打开本地作品库
adeck /path/to/project                                 # 打开单个项目的作品
```

安装程序会把运行时存放在 npx 缓存之外，并链接 `~/.local/bin/adeck`（Windows 为命令垫片）；`npm install -g artideck` 同样可用。`adeck update` 更新 CLI 与已装插件，`adeck doctor` 诊断环境，`adeck uninstall` 清理插件并保留全部作品。完整命令见 [docs/artifacts-cli.md](docs/artifacts-cli.md)。

### Claude Code 设置

Claude Code 自带云端托管 Artifacts（[Artideck 对比 Claude Artifacts](https://artideck.dev/vs/claude-artifacts)、[在 Claude Code 中使用 Artideck](https://artideck.dev/for/claude-code)）。如果想改用 Artideck 把作品留在本地仓库，在 `~/.claude/settings.json` 顶层加上这一项即可，其他配置保持不变：

```json
{
  "disableArtifact": true
}
```

### 其他工具

`npx artideck install` 支持自动配置 **Claude Code**、**Codex**、**Cursor**、**Gemini CLI**、**OpenCode**、**Pi**、**OMP**、**Copilot CLI**、**Antigravity** 以及共享 `~/.agents/skills`。**Devin CLI**、**Factory Droid**、**Kimi Code**、**Qwen Code**、**Hermes Agent**、**Muse**、**DeepSeek Harness** 和 **ZCode** 的手动插件安装命令、升级方式与注意事项统一维护在 [docs/install.md](docs/install.md)。

### 接入其他 Agent 应用

任意运行编程 Agent 的桌面应用都可以通过 MCP 将 Artideck 嵌入侧边面板（Streamable HTTP `http://127.0.0.1:27319/mcp`，提供面向 [MCP Apps](https://modelcontextprotocol.io/extensions/apps/overview) 的 `open_artifact` 工具），并通过轻量插件（`adeck integration add`）接收 `feedback` / `waiting` / `settled` / `checked` 事件。现成实现可参考 [Artideck for LobeHub](https://github.com/ryugi-dev/artideck-lobehub)，完整协议与 `main.mjs` 示例见 [docs/integrations.md](docs/integrations.md)。

### 让 AI Agent 帮你安装

本节是写给负责执行安装的 Agent 看的。

1. **先问清楚对方想装哪种，等回复后再动手。** 不要替对方做决定，也不要默认选完整流程。
   - **仅作品**（`--mode artifacts`）：九种作品格式、浏览器扩展与评论回传；原有的规划与写代码方式不变。
   - **完整流程**（`--mode full`）：作品格式加上头脑风暴、Spec、开发、验收与 worktree 工程技能。
   对方拿不准时建议先选「仅作品」，以后随时一条命令可切换。
2. **确定目标工具**：默认选你当前所在的工具，除非对方另行指定。安装器支持目标：`claude-code`、`codex`、`cursor`、`gemini`、`opencode`、`pi`、`omp`、`copilot`、`agy`（逗号分隔），或 `none`（仅装 CLI）。
3. **检查 Node.js 20.12+**，运行 `node --version`。
4. **传入明确参数以非交互方式安装**：
   ```bash
   npx artideck install --mode artifacts --harness claude-code --yes
   ```
5. **验收**：运行 `adeck doctor`，如 `adeck` 尚未进入 PATH，把安装器输出的 PATH 配置转告对方。
6. **告知收尾步骤**：重启 Agent 会话。在 Codex 中去 `/hooks` 信任 Artideck hooks；在 Claude Code 中询问是否要在 `~/.claude/settings.json` 加上 `"disableArtifact": true`（[原因](#claude-code-设置)），仅在同意后再修改。

Devin、Droid、Kimi Code、Qwen Code、Hermes Agent、Muse、DeepSeek Harness 和 ZCode 不在 `npx artideck install` 目标列表中，它们在 [docs/install.md](docs/install.md) 中的插件命令均安装完整流程且无「仅作品」选项，运行前请先说明并让对方确认。

### 遥测与版本检查

为统计安装量，安装器和首次启动 `adeck` 时各会向 Artideck Cloud 发送一次匿名记录：随机安装 ID、版本号与所选 harness，不包含任何个人、项目或作品信息；设置 `ARTIDECK_TELEMETRY=0` 或 `DO_NOT_TRACK=1` 即可关闭。登录 Artideck Cloud 时，该安装 ID 会随登录关联到你的账号（不受上述开关影响）。另外，本地服务每天最多向 npm 查询一次新版本，设置 `RYUGI_NO_UPDATE_CHECK=1` 即可关闭。

## 致谢

本项目基于 Jesse Vincent 与 [Prime Radiant](https://primeradiant.com) 开发的 [Superpowers](https://github.com/obra/superpowers) v7.0.0 分支演进而来（[UPSTREAM.md](UPSTREAM.md)）。欢迎提交 [Issue](https://github.com/Innei/artideck/issues) 和 PR，贡献规则见 [AGENTS.md](AGENTS.md)。问题交流与早期版本在 [Discord](https://discord.gg/gfurvXWtx)。

## 许可协议

技能、各工具集成与文档采用 [MIT 许可协议](LICENSE)。

发布在 npm 上的 [`artideck`](https://www.npmjs.com/package/artideck) 应用为专有软件（npm `license`：`UNLICENSED`），不包含在本仓库中。1.51.2 及更早版本曾以 AGPL-3.0-only 发布。
