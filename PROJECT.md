# 海棠 QQ 聊天机器人 - 项目全景文档

> 本文件供 AI 助手快速了解项目全貌，避免每次都重新探索。人类开发者也可参考。

---

## 一、系统架构

```
QQ 客户端
    | (QQ 私有协议)
NapCat v5.5.3 (OneBot v11 服务端, 端口 3001)
    | (WebSocket ws://127.0.0.1:3001)
Clawdbot Gateway (端口 18789/19001-dev)
    | (HTTP API)
DeepSeek V3 (文本) + Qwen-VL-Max (视觉) + DashScope ASR/TTS (语音)
    |
回复 → NapCat → QQ 客户端
     (文字 + 语音回复)
```

**海棠 QQ 号：** 2736818737
**用户"风" QQ 号：** [ADMIN_QQ]（唯一好友/管理员）

---

## 二、目录结构与关键文件

### 2.1 管理面板（本目录）
`D:\qq聊天机器人\`

| 文件 | 用途 |
|------|------|
| `PROJECT.md` | **本文件** — 项目全景文档 |
| `server.js` | 管理面板后端（端口 9966） |
| `index.html` | 管理面板前端（单页应用，暗色主题） |
| `海棠管理面板.bat` | 双击启动管理面板的批处理脚本 |
| `语音放置/` | TTS 音色克隆源音频文件存放目录 |

### 2.2 Clawdbot Gateway（聊天框架）
`D:\clawdbot-2026.1.24\`

| 路径 | 用途 |
|------|------|
| `dist/entry.js` | Gateway 入口 |
| `dist/agents/tools/message-tool.js` | 消息发送工具（含速率限制逻辑） |
| `dist/agents/pi-embedded-helpers/messaging-dedupe.js` | 消息去重 |
| `extensions/qq/src/channel.ts` | **QQ 频道插件（已大量修改）** |
| `extensions/qq/src/client.ts` | OneBot WebSocket 客户端封装 |

### 2.3 运行时状态/配置
`D:\qq聊天机器人\.clawdbot-dev\`

| 路径 | 用途 |
|------|------|
| `clawdbot.json` | **主配置文件**（模型、频道、心跳、工具等） |
| `agents/dev/sessions/*.jsonl` | 对话会话记录（JSONL 格式） |
| `agents/dev/agent/auth-profiles.json` | API 密钥存储 |
| `agents/dev/agent/models.json` | 模型配置 |
| `memory/dev.sqlite` | 记忆数据库（SQLite） |

### 2.4 工作区（人设 + 记忆 + 表情包）
`D:\qq聊天机器人\clawd-dev\`

**人设文件（每轮对话自动注入 system prompt）：**

| 文件 | 作用 | 大致行数 |
|------|------|----------|
| `SOUL.md` | 性格灵魂：说话风格、情绪状态、禁忌事项 | ~58 |
| `IDENTITY.md` | 身份背景：姓名年龄学校、作息时间表 | ~40 |
| `USER.md` | 用户关系：风=好朋友、其他=陌生人 | ~25 |
| `AGENTS.md` | 对话规则：消息限制、QQ表情用法、表情包规则 | ~246 |
| `HEARTBEAT.md` | 心跳规则：主动消息决策逻辑 | ~149 |

**记忆文件（AI 按需检索，不自动注入）：**

```
memory/
├── life/                    # 预设人生经历
│   ├── childhood.md        # 童年
│   ├── middle-school.md    # 初中
│   ├── high-school.md      # 高中
│   ├── university.md       # 大学（当前）
│   ├── family.md           # 家庭背景
│   ├── friends.md          # 朋友圈
│   └── preferences.md      # 兴趣偏好
├── people/
│   └── 风.md              # 对"风"的长期记忆
├── [YYYY-MM-DD].md         # 自动生成的每日对话摘要
└── weekly/                 # 每周压缩摘要
```

**表情包系统：**

```
stickers/
├── stickers.json           # 表情包元数据（68个，带描述/分类/频率）
└── [md5hash].jpg           # 表情包图片文件
```

### 2.5 NapCat（QQ 协议桥）
`D:\NapCat-QCE-Windows-x64-v5.5.3\NapCat-QCE-Windows-x64\`

| 文件 | 用途 |
|------|------|
| `launcher.bat` | 启动 NapCat 服务 |

---

## 三、主配置文件关键字段

文件：`D:\qq聊天机器人\.clawdbot-dev\clawdbot.json`

```
模型配置:
  文本模型: deepseek/deepseek-chat (DeepSeek V3)
  视觉模型: dashscope/qwen-vl-max (通义千问)
  视觉备选: dashscope/qwen-vl-plus
  语音识别(ASR): dashscope/qwen-omni-turbo
  语音合成(TTS): qwen3-tts-vc-2026-01-22 (克隆音色: qwen-tts-vc-haitang-voice-20260221143113323-35f7)

QQ 频道配置:
  WebSocket: ws://127.0.0.1:3001
  管理员: [ADMIN_QQ]
  requireMention: false（私聊不需要@）
  maxMessageLength: 4000
  rateLimitMs: 1000

心跳配置:
  间隔: 3分钟
  目标: qq / [ADMIN_QQ]
  活跃时段: 07:00 - 01:00

上下文管理:
  pruning: cache-ttl, ttl=1h
  compaction: safeguard 模式
```

---

## 四、已做的关键代码修改

### 4.1 channel.ts（QQ 频道插件）
路径：`D:\clawdbot-2026.1.24\extensions\qq\src\channel.ts`

1. **resolveInlineStickers()（~第 750-776 行）**
   - 将 `[sticker:名称]` 转换为 `[CQ:image,file=base64://...]`
   - 兼容新旧 stickers.json 格式：`typeof entry === 'string' ? entry : entry?.file`

2. **图片分离发送（两处）**
   - 入站回复路径（~第 1617 行）：在 splitMessage 前提取 `[CQ:image,...]` 段，文字和图片分开发送
   - 出站 sendText 路径（~第 1804 行）：同样的图片分离逻辑
   - 原因：splitMessage 按 4000 字符切割会破坏 base64 编码的 CQ 码

3. **base64 图片数据屏蔽**
   - 收到图片消息时，AI 只看到 `[图片]` 标记，不会看到原始 base64 数据

4. **语音识别 ASR（~第 220-350 行）**
   - **音频获取优先级**：fileRef（get_record→MP3）→ pathRef（本地文件）→ urlRef（CDN）
   - **SILK 格式检测**：检查 `#!SILK` 魔数字节，若为 SILK 则自动调用 get_record 转 MP3
   - **ASR 幻觉过滤**：过滤 `[Applause]`、`[Music]`、`[Laughter]` 等虚假转录结果
   - **ASR 模型**：DashScope `qwen-omni-turbo`，接收 base64 MP3 音频

5. **语音合成 TTS（~第 356-410 行）**
   - **synthesizeSpeech() 函数**：独立模块化设计，后续换 API 只需改此函数
   - 调用 DashScope `qwen3-tts-vc-2026-01-22` 模型 + 克隆音色
   - 音色 ID：`qwen-tts-vc-haitang-voice-20260221143113323-35f7`
   - 文本清理：去掉 CQ 码和 sticker 标记后再合成
   - 超过 200 字不合成，失败不影响文字消息正常发送

6. **语音回复触发机制（outbound.sendText + 模块级 _pendingVoiceReplies）**
   - 收到语音消息时，将目标 ID 加入 `_pendingVoiceReplies` Set
   - AI 通过 message tool 发送第一条文字回复时，在 `outbound.sendText` 中检查 Set
   - 匹配则合成语音并通过 `[CQ:record,file=URL]` 发送，然后从 Set 中移除
   - dispatch 完成后自动清理残留条目
   - **只在用户发了语音时才触发语音回复**，普通文字不触发

### 4.2 message-tool.js（消息速率限制）
路径：`D:\clawdbot-2026.1.24\dist\agents\tools\message-tool.js`

- 第 16 行：`MAX: 3, RESET_MS: 10000`（每 10 秒最多 3 条消息）
- 被拦截的消息不更新计数器和时间戳（修复了死锁 bug）
- 拦截 base64/CQ:image 内容出现在消息文本中

### 4.3 messaging-dedupe.js（去重阈值）
路径：`D:\clawdbot-2026.1.24\dist\agents\pi-embedded-helpers\messaging-dedupe.js`

- `MIN_DUPLICATE_TEXT_LENGTH` 从 10 改为 1（中文短消息去重）

---

## 五、管理面板功能

启动方式：`node server.js`（在本目录），访问 `http://127.0.0.1:9966`

| 功能 | 说明 |
|------|------|
| 控制台 | NapCat/Gateway 启停控制、实时日志查看 |
| 人设文件编辑 | SOUL/IDENTITY/USER/AGENTS/HEARTBEAT 在线编辑 |
| 主配置编辑 | clawdbot.json 在线编辑 |
| API 管理 | 切换模型、配置 API Key、测试连接 |
| 表情包管理 | 缩略图画廊、上传/编辑/删除、同步到 AGENTS.md |

### 管理面板 API 清单

| 端点 | 方法 | 用途 |
|------|------|------|
| `/api/files` | GET | 文件列表 |
| `/api/file/:id` | GET/PUT | 读取/保存文件 |
| `/api/status` | GET | 服务状态 |
| `/api/service/:name/:action` | POST | 启停服务 |
| `/api/logs/:name` | GET | 服务日志 |
| `/api/models` | GET/PUT | 模型配置 |
| `/api/test-connection` | POST | 测试 API 连接 |
| `/api/stickers` | GET/POST | 表情包列表/上传 |
| `/api/stickers/image/:filename` | GET | 表情包图片 |
| `/api/stickers/:name` | PUT/DELETE | 更新/删除表情包 |
| `/api/stickers/sync-agents` | POST | 同步表情包到 AGENTS.md |

---

## 六、表情包系统

### 数据格式（stickers.json）
```json
{
  "花花": {
    "file": "f6ed2a3e860968f2f84f1dc317578b81.jpg",
    "description": "小人头顶小花笑",
    "usage": "开心、可爱、心情好",
    "category": "可爱/撒娇类",
    "frequency": "high"
  }
}
```

### 分类（9 个）
困惑/疑问类、无语/嫌弃类、开心/得意类、难过/委屈类、愤怒/暴躁类、搞怪/玩梗类、可爱/撒娇类、围观/吃瓜类、其他

### 频率分级
- **high**（6个）：花花、嘿嘿、可怜猫、委屈巴巴、捂嘴、兔兔
- **medium**（8个）：害羞、贴贴、卖萌、笑哭OK、无语、疑惑猫、狗头、吃手手
- **low**（54个）：其余所有

### AI 使用流程
1. AGENTS.md 中的表情包表格作为 system prompt 注入
2. AI 根据上下文自主决定是否发表情包、发哪个
3. AI 在回复中写 `[sticker:花花]`
4. Gateway 的 `resolveInlineStickers()` 查 stickers.json → 读图片 → 转 base64 → 生成 CQ 码
5. 通过 NapCat 发送到 QQ

### AGENTS.md 同步标记
表情包部分在 `<!-- STICKERS_START -->` 和 `<!-- STICKERS_END -->` 之间，管理面板的"同步到 AGENTS.md"功能会自动更新此区域。

---

## 七、语音系统

### 语音识别（ASR）流程
```
用户发语音 → QQ → NapCat（SILK 格式）
    → get_record API（SILK→MP3 转换）
    → Base64 编码 → DashScope qwen-omni-turbo ASR
    → 转录文本 → 注入对话上下文
```

### 语音合成（TTS）流程
```
AI 生成文字回复 → message tool → outbound.sendText
    → 检查 _pendingVoiceReplies（用户是否发了语音？）
    → synthesizeSpeech()（DashScope TTS，克隆音色）
    → 返回音频 URL（OSS 临时链接，24h 有效）
    → [CQ:record,file=URL] → NapCat → QQ 语音消息
```

### 音色克隆
- **API**：DashScope `qwen-voice-enrollment`
- **源音频**：`C:\Users\24483\Desktop\qq聊天机器人\语音放置\` 下的音频文件
- **克隆音色 ID**：`qwen-tts-vc-haitang-voice-20260221143113323-35f7`
- **目标模型**：`qwen3-tts-vc-2026-01-22`

### 设计原则
- **文字优先**：文字消息始终发送，语音是额外附加的（TTS 失败不丢消息）
- **仅语音触发**：只在用户发语音时才回语音，文字聊天不触发 TTS
- **可替换模块**：`synthesizeSpeech()` 函数独立封装，后续换其他 TTS API 只改此函数
- **长度限制**：超过 200 字不合成语音
- **首条回复**：只对 AI 的第一条文字回复合成语音（避免多条语音刷屏）

---

## 八、角色设定概要

- **姓名：** 海棠
- **年龄：** 20 岁（2005.6.24，巨蟹座）
- **身份：** 湖北师范大学历史学（师范）大三学生
- **家乡：** 武汉市黄陂区
- **学校：** 湖北师范大学（黄石市）

### 性格核心
- 表面开朗热情，内在因家庭原因比同龄人成熟
- 真实不完美：会发脾气、会懒、会无聊、会敷衍
- 只对真正信任的人敞开心扉

### 说话风格
- 自然随意，像真实大学女生的 QQ 聊天
- 消息长度不一：从一个"嗯"到一大段吐槽
- 口头禅：嗯/啊/哦/哈/行/好/嘿
- 网络用语：绝了/离谱/笑死/无语/真的假的
- 偶尔打错字/用拼音缩写

### 关系层级
- **风（好朋友）：** 什么都聊、互相吐槽、不需要客气
- **其他人：** 真实陌生人逻辑——礼貌但保持距离，慢热

---

## 九、启动流程

### 推荐：一键启动

双击 `D:\qq聊天机器人\一键启动.bat`

脚本自动完成：
1. 清理残留 lock 文件（防止 "already running" 报错）
2. 清理占用端口 3001/18789 的残留进程
3. 新窗口启动 NapCat（等待 5 秒）
4. 当前窗口启动 Gateway（`--dev` 模式，端口 18789）

等待输出 `[QQ] Logged in as: 疯 (2736818737)` 即表示启动成功。

### 手动启动顺序

1. **启动 NapCat：** 双击 `D:\qq聊天机器人\NapCat\NapCat-QCE-Windows-x64\launcher.bat`
   - 等待输出 "WebSocket service listening on port 3001"

2. **启动 Gateway：**
   ```bash
   cd D:\qq聊天机器人\clawdbot-2026.1.24
   node dist/entry.js gateway --dev
   ```
   - `--dev` 使用 `.clawdbot-dev` 配置目录，端口 18789

3. **（可选）启动管理面板：** 双击 `海棠管理面板.bat` 或运行 `node server.js`
   - 访问 `http://127.0.0.1:9966`

### 人设修改生效
编辑 .md 文件后，在 QQ 对话中发送 `/newsession` 即可生效。

---

## 十、已知问题与解决方案

| 问题 | 原因 | 解决方案 |
|------|------|----------|
| Gateway 启动报 "already running" | 残留锁文件 | 删除 `.clawdbot-dev` 下的 `*.lock` 文件 |
| Bot 发 2-3 条消息就不说话了 | message-tool.js 速率限制 RESET_MS 太长 | 已修复为 10 秒重置 |
| 聊天中出现大量 base64 乱码 | splitMessage 切断了 CQ:image 码 | 已修复：图片分离发送 |
| NapCat 崩溃 | 被大量 base64 数据冲击 | 上述修复防止了此问题 |
| 语音消息被识别为 [Applause]/[Music] | ASR 模型收到 SILK 格式音频产生幻觉 | 已修复：优先转 MP3 + SILK 检测 + 幻觉过滤 |
| TTS 语音回复不触发 | 代码放在 deliver 回调，但 AI 通过 message tool 发送 | 已修复：移至 outbound.sendText 路径 |
| 消息带 [from #qq:bot] 前缀 | crossContext marker 开启 | 配置中已设为 false |

---

## 十一、心跳系统要点

- 每 3 分钟触发一次，AI 决定是否主动发消息
- 大多数情况返回 `HEARTBEAT_OK`（不发消息）
- **绝对不能：** 对方没回就再发（Case C）
- **可以：** 无聊时偶尔主动找人聊（Case D）
- 活跃时段 07:00-01:00，凌晨 1 点后自动睡觉
- 每次心跳最多发 1 条消息

---

## 十二、开发注意事项

### 修改人设文件后
- 直接编辑 `D:\qq聊天机器人\clawd-dev\` 下的 .md 文件
- 或通过管理面板编辑
- QQ 中发 `/newsession` 生效

### 修改 Gateway 代码后
- 需要重启 Gateway 进程
- 如果修改的是 TypeScript（.ts），需要先编译

### 修改管理面板后
- 修改 server.js/index.html 后重启 `node server.js`
- 前端改动刷新浏览器即可（server.js 每次读取文件）

### 重要路径速查
```
主配置:     D:\qq聊天机器人\.clawdbot-dev\clawdbot.json
人设目录:   D:\qq聊天机器人\clawd-dev\
表情包:     D:\qq聊天机器人\clawd-dev\stickers\
会话日志:   D:\qq聊天机器人\.clawdbot-dev\agents\dev\sessions\
Gateway:    D:\qq聊天机器人\clawdbot-2026.1.24\
NapCat:     D:\qq聊天机器人\NapCat\NapCat-QCE-Windows-x64\
管理面板:   D:\qq聊天机器人\
```
