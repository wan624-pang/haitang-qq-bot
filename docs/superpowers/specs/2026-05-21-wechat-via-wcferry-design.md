# 微信接入设计：通过 WeChatFerry 把 QQ 能力移植到微信

**日期**：2026-05-21
**项目根目录**：`C:\Users\24483\Desktop\qq聊天机器人\`
**状态**：设计稿，待用户审核 → writing-plans

---

## 一、目标

把 QQ 端「海棠」已有的聊天能力移植到微信端，让海棠在一个独立的微信号上以"普通好友"的身份和用户聊天。

**核心要求**：
1. 微信扫码登录一次即接管（不要每次启动都扫码）
2. 微信号在对方眼里看起来是普通好友，不是 AI 助手
3. QQ 和微信会话独立，但**共用一套系统**（人设、表情包、API、管理面板、代码进程）
4. 用户日常的微信主号**完全不受影响**（与机器人微信号在同一台电脑上隔离运行）
5. 先把整个流程跑通，长期记忆共享等细节后续单独立项

---

## 二、技术选型

### 2.1 协议桥选型：W1-γ（WeChatFerry + 微信 3.9.12.51 绿色版）

| 候选 | 状态 | 决策 |
|------|------|------|
| `@tencent-weixin/openclaw-weixin`（腾讯官方机器人 API） | 已在项目里，但**显式 AI 身份**，对方能看出是机器人 | ❌ 不符合需求 1+2 |
| WeChatFerry + PC 微信 3.9.12.51 | Hook 注入，成熟稳定，社区最大 | ✅ **选定** |
| wxhook（适配微信 4.1.x） | 开源版功能受限，完整版要加 QQ 群获取 | ❌ 风险 + 不确定性 |
| wx_claw（UI 自动化） | 只声明支持 4.0.x；UI 自动化拿不到语音字节 | ❌ 微信端 ASR 做不了 |
| wechaty + PadLocal | 付费月服务 | ❌ 用户未选 |

**决策理由**：
- WCF 是这条赛道最成熟的项目，文档/社区/SDK 完善
- 用绿色版微信 3.9.12.51 解决"不影响主号微信 4.1"的问题（详见 §2.3）
- 与 QQ 侧 NapCat 架构对称：都是"独立的协议桥进程 + Gateway 通过 HTTP 对接"

### 2.2 集成方式：wcfhttp sidecar

WeChatFerry 提供多种客户端（Python / Node.js / Go / Rust），但项目选择 **wcfhttp**（基于 wcferry 的 HTTP 封装）作为独立 Python sidecar 进程。

**理由**：
- 架构与 NapCat 对称：独立进程、HTTP 协议、好故障隔离
- Python 客户端最成熟，遇到问题社区支持最好
- Gateway（Node.js）通过 HTTP 调用即可，不引入 ctypes/FFI 复杂度

### 2.3 多版本微信共存方案

用户的 PC 微信是 4.1.x，是日常主号。WCF 只适配 3.9.12.51。解决方案：

- **不动**用户现有的 4.1.x 安装版微信（继续日常使用，继续自动更新）
- **额外**下载 PC 微信 3.9.12.51 **绿色版**，解压到 `C:\WeChat_for_bot\`（独立目录）
- 启动绿色版 → 弹出独立的微信窗口 → 扫码登录机器人小号
- WCF 通过 PID 注入这个独立进程，与 4.1.x 主号互不影响
- 数据隔离：绿色版默认把聊天数据写在自己的目录下，不污染主号 `Documents/WeChat Files/`

**已知坑**（里程碑 0 处理）：
- 旧版本登录可能提示"版本过低"——需要 hosts 屏蔽升级检查或用社区 patch
- 绿色版下载来源——WCF 项目 README 有 3.9.12.51 安装包链接，是已知可信来源

---

## 三、总体架构

```
┌─ QQ 这条线（不动）────────────────────────────┐
│ QQ 主号                                        │
│   ↕ QQ 私有协议                                 │
│ QQ 机器人小号 2736818737（NapCat 接管）         │
│ NapCat（独立进程，端口 3001，OneBot WS）        │
│   ↕ WebSocket                                   │
│ Gateway extensions/qq/                          │
└──────────────┬──────────────────────────────────┘
               │
               ▼
       Gateway（Node.js 主进程，端口 18789）
               ▲
┌──────────────┴──────────────────────────────────┐
│ Gateway extensions/wcf-bridge/  ← 新建           │
│   ↕ HTTP（Gateway → wcfhttp 发送）              │
│   ↕ HTTP Webhook（wcfhttp → Gateway 推消息）    │
│ wcfhttp（Python sidecar，默认端口 9999）         │
│   ↕ nng RPC（本地，默认端口 10086）             │
│ wcferry sdk.dll（注入到下面的微信进程）          │
│   ↕ Hook                                        │
│ PC 微信 3.9.12.51 绿色版（C:\WeChat_for_bot\）  │
│   ← 登录机器人微信小号                          │
│                                                 │
│ 【完全独立】                                     │
│ PC 微信 4.1.x 安装版（用户日常主号，不被注入）  │
└──────────────────────────────────────────────────┘

共享层（QQ 和微信都用）:
  ├─ 人设 clawd-dev/*.md
  ├─ 表情包 stickers/
  ├─ AI 模型 & API Keys（.clawdbot-dev/clawdbot.json）
  ├─ 速率限制 / 去重 / 心跳（Gateway 框架层）
  └─ 管理面板（端口 9966）
```

---

## 四、最终能力对照表

| 能力 | QQ | 微信 | 备注 |
|------|----|------|------|
| 文字收发 | ✅ | ✅ | 对等 |
| 图片接收（屏蔽 base64 给 AI） | ✅ | ✅ | 对等 |
| 图片发送（splitMessage 前分离） | ✅ | ✅ | 对等 |
| 表情包 `[sticker:名称]` | ✅ | ✅ | 对等，走 WCF `send_image` |
| 视觉模型看图（qwen-vl-max） | ✅ | ✅ | 对等 |
| 接收语音 ASR | ✅ | ✅ | 对等，WCF `smc.silk_to_mp3` |
| **发送语音 TTS** | ✅ | ❌ | **WCF 不支持发语音**；微信端海棠用文字回复 |
| 心跳主动消息 | ✅ | ✅ | 对等 |
| 速率限制 / 去重 | ✅ | ✅ | 框架层共用 |
| 会话隔离（QQ/微信互不串台） | — | — | `agents.mode = per-channel-per-peer` |
| 人设 / 记忆库 | 共用 | 共用 | 长期记忆细化后续单独立项 |

---

## 五、关键设计决策

| 决策 | 选择 | 理由 |
|------|------|------|
| 新建 `wcf-bridge` 还是改造 `openclaw-weixin` | **新建 `extensions/wcf-bridge/`** | 协议完全不同（WCF Hook vs 腾讯官方 HTTP）；保留 openclaw-weixin 不动 |
| channelId 命名 | `wechat` | 与 `qq` 对称；简洁 |
| WCF 客户端语言 | Python（wcfhttp） | 社区最熟，Gateway 通过 HTTP 调用 |
| 微信版本 | 3.9.12.51 绿色版 | WCF v39.5.0 适配版本，绿色版可与 4.1 主号共存 |
| 会话隔离粒度 | `per-channel-per-peer` | QQ/微信完全分开，同平台多 peer 也分开 |
| 微信端 TTS | **不实现** | WCF 不支持；workaround 都不靠谱（用户已确认接受） |
| 长期记忆共享 | **后续单独立项** | 用户明确说细节后修 |
| 微信端"管理员/唯一好友"概念 | **暂不实现** | 先让所有微信好友都能正常聊；多人场景出现再加 |

---

## 六、新增扩展插件设计

### 6.1 目录结构

```
clawdbot-2026.1.24/extensions/wcf-bridge/   ← 新建
├── package.json
├── openclaw.plugin.json
├── clawdbot.plugin.json
├── index.ts
├── README.md
└── src/
    ├── channel.ts              ← 插件主入口
    ├── inbound.ts              ← 接 wcfhttp webhook，转 Gateway ChannelMessage
    ├── outbound.ts             ← 接 Gateway 出站，调 wcfhttp HTTP API 发送
    ├── stickers.ts             ← resolveInlineStickers（从 QQ 移植）
    ├── voice.ts                ← ASR：SILK→MP3 → qwen-omni-turbo
    ├── media.ts                ← 图片接收/发送、splitMessage 前分离
    ├── http-server.ts          ← Webhook HTTP server（监听 wcfhttp 推消息）
    └── wcf-client.ts           ← wcfhttp HTTP API 客户端封装
```

### 6.2 配置项（写入 `clawdbot.json`）

新增 `wcf-bridge` 配置块：

```json
{
  "plugins": {
    "entries": {
      "qq": { "enabled": true },
      "openclaw-weixin": { "enabled": false },
      "wcf-bridge": {
        "enabled": true,
        "wcfhttp": {
          "baseUrl": "http://127.0.0.1:9999",
          "webhookPort": 9998
        },
        "myWxid": "wxid_xxx",
        "rateLimitMs": 1000,
        "maxMessageLength": 2000
      }
    }
  },
  "agents": {
    "mode": "per-channel-per-peer"
  }
}
```

同时把现有的 `openclaw-weixin.enabled` 改为 `false`（保留配置但不启用）。

### 6.3 心跳改动

`HEARTBEAT.md` 当前是 `target = qq / [ADMIN_QQ]`，要改为支持多 channel target：

```
活跃通道：
  - qq: [ADMIN_QQ]（风的 QQ）
  - wechat: <风的微信 wxid>（待登录后确定）

每次心跳：选择当前最适合发的通道（任一）
```

### 6.4 USER.md 改动

新增对"风"的微信 wxid 标识：

```markdown
## 风（好朋友）

- QQ 号：[ADMIN_QQ]
- 微信 wxid：wxid_xxxxx（待填）
- 关系：好朋友、互相吐槽、不需要客气
```

---

## 七、里程碑分解

### 里程碑 0：环境准备（人工 + 一次性）

**用户侧**：
1. 在 `C:\WeChat_for_bot\` 解压 PC 微信 3.9.12.51 绿色版
2. 启动它，扫码登录机器人小号（绿色版独立进程，主号 4.1 完全不动）
3. 主号微信加这个小号为好友
4. 关闭这个绿色版微信的"自动更新"（如有）
5. 如出现"版本过低"提示：用 hosts 屏蔽 / patch（详细步骤会在实施计划里给）

**Claude 侧**：
1. 项目根目录添加 `wcf-deps/` 子目录（Python 虚拟环境 + wcferry/wcfhttp）
2. 写 `wcfhttp 启动.bat`（启动 Python sidecar）
3. 验证：用 curl 调 wcfhttp 的 `/text` 接口，主号能收到来自小号的"hello world"

**退出条件**：
- 主号能收到由 wcfhttp 通过命令行触发发送的文字
- wcfhttp webhook 能推送主号发来的文字（通过简单的 HTTP 抓包验证）

### 里程碑 1：基础闭环（最小可聊）

**目标**：海棠通过小号能和主号文字聊天，行为和 QQ 端一致

**代码改动**：
- 新建 `extensions/wcf-bridge/`（详见 §6.1）
- `channel.ts`：注册 channelId = `wechat`，启动 webhook HTTP server
- `inbound.ts`：把 wcfhttp 推来的消息转成 Gateway `ChannelMessage`，附带 `peer = wxid_xxx`
- `outbound.ts`：通过 HTTP 调用 wcfhttp 发文字
- 修改 `clawdbot.json`：启用 `wcf-bridge`、关闭 `openclaw-weixin`、开 `per-channel-per-peer`
- 修改 `HEARTBEAT.md`：心跳支持 target=wechat
- 修改 `USER.md`：加入风的微信 wxid

**退出条件**：
- 主号微信发"在吗" → 海棠用人设口吻回复
- 主号 QQ 发"在吗" → 海棠回复（保证 QQ 没坏）
- 两端会话不串话题

### 里程碑 2：图片 + 表情包

- inbound：WCF 推图片消息 → 拿到本地文件路径 → 给 AI 看 `[图片]` 标记
- 视觉模型路径：单独读图片字节给 qwen-vl-max
- outbound：把 QQ 的 splitMessage 前图片分离逻辑搬到 wcf-bridge
- 移植 `resolveInlineStickers`：`[sticker:花花]` → 查 `stickers.json` → 调 wcfhttp `send_image`

**退出条件**：
- 主号发图给海棠 → 海棠"看见"并自然回应
- 海棠 AI 写 `[sticker:花花]` → 主号微信收到表情包图片（而不是字面的 `[sticker:花花]` 字符串）

### 里程碑 3：语音 ASR（只接收，不发）

- inbound：WCF 推语音消息 → 拿到 `.silk` 文件路径 → 调 wcferry `smc.silk_to_mp3` 转 MP3 → base64 → DashScope qwen-omni-turbo → 转录文本注入对话
- ASR 幻觉过滤（`[Applause]/[Music]/[Laughter]` 等）从 QQ 复用
- TTS 跳过：人设上可加"如果对方发语音，海棠用文字回'刚才录不了'之类"

**退出条件**：
- 主号发语音"晚上一起吃饭吗" → 海棠用文字回复，且内容体现她"听懂了"

### 里程碑 4：管理面板集成

- `server.js` 新增 service：`wcfhttp`（启停）、`wechat-state`（小号在线状态）
- `index.html` 新增微信面板：启停按钮、日志查看、状态显示
- 把"绿色版微信窗口启停"也封装进面板（可选）

**退出条件**：
- 面板上一键启动整套（NapCat + wcfhttp + Gateway + Panel）
- 微信端意外掉线时面板能显示

### 里程碑 5：文档 + 一键启动

- 更新 `PROJECT.md`：补微信整章、修正所有过时的 `D:\` → `C:\Users\24483\Desktop\qq聊天机器人\` 路径
- 新增 `一键启动_完整版.bat`：绿色版微信 + NapCat + wcfhttp + Gateway + Panel 一条龙
- 整理废弃脚本：`_wx_debug.bat` / `微信启动_调试.bat` / `微信扫码登录.bat` 移到 `_archive/`（它们是 openclaw-weixin 时代的产物）

---

## 八、风险 / 开放问题

1. **微信版本绑死**：WCF v39.5.0 只适配 3.9.12.51。如果腾讯强推新版逼登录失败，要订阅 WCF 更新或换协议桥。
2. **绿色版获取**：3.9.12.51 安装包要从可信来源（WCF 项目 README 提供的链接）下载，注意校验。
3. **小号封禁风险**：第三方协议有封号风险，建议用白号（注册半年+）、留好重扫 SOP。
4. **wcfhttp 进程稳定性**：Python 进程要能自动重启（里程碑 4 在面板里加这功能）。
5. **视觉模型字节路径差异**：QQ 走 base64，WCF 给本地文件路径——`wcf-bridge` 里要先读文件再交给视觉模型（里程碑 2 落实）。
6. **Webhook 端口冲突**：wcfhttp webhook 用 9998 端口（备选）；Gateway 当前用 18789；面板用 9966；NapCat 用 3001。互不冲突。
7. **数据目录隔离**：绿色版微信默认数据目录是它自己的子目录；要确认不污染主号 `Documents/WeChat Files/`，里程碑 0 验证。

---

## 九、后续可扩展项（不在本 spec 范围）

- **长期记忆库共享设计**：QQ 和微信看到的"风"是否是同一个朋友（详见 `记忆与遗忘系统设计.md`）
- **微信群聊支持**：当前 spec 只覆盖私聊
- **微信端 TTS workaround**：Android Xposed 模块 `weixin-wxposed-silk-voice`（如果有强需求）
- **多微信号同时接管**：当前 spec 只支持一个微信号

---

## 十、验收标准（整个 spec 完成后）

- [ ] 主号微信发"在吗" → 海棠在 60 秒内回复
- [ ] 主号微信发图 → 海棠能"看见"并回应
- [ ] 主号微信发语音 → 海棠用文字回复，内容体现她听懂了
- [ ] 海棠在微信端回复时能用表情包 `[sticker:xxx]`
- [ ] 心跳能在微信端发起主动消息
- [ ] QQ 端所有原有功能不受影响（回归测试）
- [ ] 用户日常微信 4.1.x 主号完全不受影响（聊天/朋友圈/支付等）
- [ ] 管理面板可一键启停整套
- [ ] PROJECT.md 包含正确的微信章节和路径
