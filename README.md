# 海棠 QQ 聊天机器人

一个有完整人设的 QQ AI 聊天机器人，扮演一个 20 岁的湖北师大女大学生。基于 [Clawdbot](https://github.com/) + NapCat + DeepSeek/Qwen，支持文字、图片、语音多模态对话。

## ✨ 特色

- **拟人化对话**：基于多文件人设系统（性格、身份、关系、对话规则），不是冷冰冰的 AI 助手
- **多模态**：文字 + 图片识别（Qwen-VL）+ 语音 ASR/TTS（克隆音色）
- **表情包系统**：68 张表情包按情绪/场景分类，AI 自主选用
- **主动消息（心跳）**：每 3 分钟评估一次是否主动发起对话，模拟真人聊天节奏
- **长期记忆**：人生记忆 + 对特定人的认知 + 每日聊天摘要
- **可视化管理面板**：浏览器内编辑人设、配置 API、管理表情包

## 🏗️ 架构

```
QQ 客户端
    ↓
NapCat（OneBot v11 服务端，端口 3001）
    ↓ WebSocket
Clawdbot Gateway（端口 18789）
    ↓
DeepSeek V3（文本）+ Qwen-VL-Max（视觉）+ DashScope（ASR/TTS）
```

详细架构、目录结构、关键代码改动见 [`PROJECT.md`](PROJECT.md)。

## 📦 仓库内容

| 路径 | 说明 |
|------|------|
| `PROJECT.md` | 项目全景文档（详细架构 / 代码改动 / 已知问题） |
| `记忆与遗忘系统设计.md` | 记忆系统的设计思路与规划 |
| `server.js` / `index.html` | 浏览器管理面板（端口 9966） |
| `clawd-dev/` | 人设文件（SOUL/IDENTITY/USER/AGENTS/HEARTBEAT）+ 预设人生记忆 + 表情包 |
| `*.bat` / `*.ps1` / `*.vbs` | Windows 启动/托盘脚本 |
| `docs/superpowers/` | 微信适配（WeChatFerry）的设计文档 |

## ⚠️ 仓库不包含

为了隐私与体积，以下内容**不在仓库中**：

- **API 密钥与运行时配置**（`.clawdbot-dev/`）
- **聊天会话记录**（包含真人对话内容）
- **对特定用户的长期记忆**（`clawd-dev/memory/people/`）
- **每日聊天摘要**（`clawd-dev/memory/20*.md`）
- **Clawdbot 框架本体**（1.29 GB 第三方代码，从上游获取）
- **NapCat 二进制**（429 MB，从 [NapCat 官方](https://github.com/NapNeko/NapCatQQ) 下载）
- **WeChatFerry venv**

## 🚀 复现使用

> 这个仓库是**人设 + 配置 + 自定义代码**，不是开箱即用的安装包。要让它跑起来，需要自己准备：

1. **Clawdbot 框架**：放到 `clawdbot-2026.1.24/` 目录
2. **NapCat**：下载放到 `NapCat/` 目录
3. **API 密钥**：在 `.clawdbot-dev/agents/dev/agent/auth-profiles.json` 中配置 DeepSeek + DashScope
4. **修改个人配置**：把代码中的 bot QQ 号（`2736818737`）、`[ADMIN_QQ]` 占位符替换为你自己的
5. **音色克隆**（可选）：在 DashScope 上传你想克隆的音色，把 ID 写入 clawdbot.json

启动方式见 `PROJECT.md` 第九节。

## 🎨 人设修改

直接编辑 `clawd-dev/` 下的 .md 文件即可：

- `SOUL.md` — 说话风格 / 情绪 / 禁忌
- `IDENTITY.md` — 身份背景 / 作息
- `USER.md` — 对不同人的称呼与亲密度
- `AGENTS.md` — 对话规则 / 表情包用法
- `HEARTBEAT.md` — 主动消息决策逻辑

改完在 QQ 中发 `/newsession` 生效。

## 📝 许可

私人项目，仅供学习参考。表情包来自网络，仅供学习使用。
