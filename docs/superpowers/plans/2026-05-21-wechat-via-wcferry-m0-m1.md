# 微信接入 (WeChatFerry) 实施计划 — M0+M1

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 让海棠通过一个独立的微信小号能和用户主号文字对话，复用现有人设/API/管理面板，QQ 端不受影响。

**Architecture:** 新增 Gateway 插件 `wcf-bridge`（TypeScript），通过 HTTP 双向对接 wcfhttp（Python sidecar），wcfhttp 注入 PC 微信 3.9.12.51 绿色版进程。绿色版微信与用户日常的 4.1.x 主号在同一台机器上完全独立运行。

**Tech Stack:** TypeScript（Gateway 插件）、Node.js（HTTP 服务器、HTTP 客户端）、Python 3.10/3.11（wcfhttp sidecar）、wcferry/wcfhttp（pip 包）、PC 微信 3.9.12.51 绿色版（WCF 适配版本）。

**Scope of this plan:** 仅覆盖 spec §7 的里程碑 0（环境准备）+ 里程碑 1（基础闭环）。M2-M5 将在 M1 端到端验证通过后单独立计划——因为 wcfhttp 的真实 API 行为、消息回调格式、视觉/语音字节通路在 M1 跑通前都是未确认的，提前写 M2-M5 详细任务会引入大量假设。

**项目根目录：** `C:\Users\24483\Desktop\qq聊天机器人\`（Windows 11，PowerShell）

**关键先验事实：**
- 项目不是 git 仓库（`Is a git repository: false`）。所有"提交"步骤替换为"检查点：手动验证 + 在本地记录进度"
- Gateway 插件加载机制：`extensions/<name>/` 下放 `index.ts` + `package.json`（含 `openclaw.extensions` 字段）+ `*.plugin.json`，Gateway 自动加载 TypeScript（无需预编译，沿用现有 qq/openclaw-weixin 模式）
- 现有 QQ 插件位于 `clawdbot-2026.1.24/extensions/qq/`，是参考模板（但比较复杂，2461 行）；openclaw-weixin 是更接近的简化模板（452 行）
- 主配置文件：`.clawdbot-dev/clawdbot.json`
- 人设文件：`clawd-dev/*.md`
- 当前用户的 PC 微信版本是 4.1.x（日常用，不动）

---

## 文件结构

### 本计划新建

```
C:\WeChat_for_bot\                                ← 新建独立目录（NOT 项目内）
  └── WeChat.exe（3.9.12.51 绿色版解压后的文件）

C:\Users\24483\Desktop\qq聊天机器人\
├── wcf-deps\                                    ← 新建
│   ├── requirements.txt
│   ├── README.md
│   ├── _start_wcfhttp.bat                       （手动启动 wcfhttp 的脚本）
│   └── venv\                                     （Python 虚拟环境，运行时生成）
│
├── clawdbot-2026.1.24\
│   └── extensions\
│       └── wcf-bridge\                          ← 新建插件
│           ├── package.json
│           ├── openclaw.plugin.json
│           ├── clawdbot.plugin.json
│           ├── index.ts                          （插件入口）
│           ├── README.md
│           └── src\
│               ├── channel.ts                    （ChannelPlugin 实现，文字收发版）
│               ├── runtime.ts                    （runtime singleton，模仿 qq）
│               ├── config.ts                     （配置 schema）
│               ├── wcf-client.ts                 （wcfhttp HTTP 客户端封装）
│               ├── http-server.ts                （webhook 接收服务器）
│               ├── inbound.ts                    （wcfhttp msg → Gateway message）
│               ├── outbound.ts                   （Gateway reply → wcfhttp send_text）
│               └── types.ts                      （wcfhttp 消息体类型定义）
│
└── docs\superpowers\plans\
    └── 2026-05-21-wechat-via-wcferry-m0-m1.md   （本文件）
```

### 本计划修改

```
.clawdbot-dev\clawdbot.json                      （启用 wcf-bridge、关闭 openclaw-weixin、开 per-channel-per-peer）
clawd-dev\HEARTBEAT.md                           （心跳支持 wechat target）
clawd-dev\USER.md                                 （加风的 wxid）
```

---

## Phase M0：环境准备

### Task 0.1：确认 Python 可用 + 创建虚拟环境

**Files:**
- Create: `C:\Users\24483\Desktop\qq聊天机器人\wcf-deps\`（目录）

- [ ] **Step 1：检查 Python 版本**

Run（PowerShell）：
```powershell
py -3.10 --version; py -3.11 --version; python --version
```

Expected: 任一命令输出 `Python 3.10.x` 或 `Python 3.11.x`。  
如果都没有，去 https://www.python.org/downloads/ 下载安装 3.10 或 3.11（注意：3.12+ 安装 wcferry 时 pynng 编译可能失败，WCF FAQ 明确建议 3.9~3.11）。

- [ ] **Step 2：创建项目专用的 Python 虚拟环境**

Run：
```powershell
mkdir "C:\Users\24483\Desktop\qq聊天机器人\wcf-deps"
cd "C:\Users\24483\Desktop\qq聊天机器人\wcf-deps"
py -3.10 -m venv venv
.\venv\Scripts\Activate.ps1
python --version
```

Expected: 提示符前出现 `(venv)`，`python --version` 输出 3.10.x。

- [ ] **Step 3：检查点**

Run：
```powershell
Test-Path "C:\Users\24483\Desktop\qq聊天机器人\wcf-deps\venv\Scripts\python.exe"
```

Expected: `True`。

---

### Task 0.2：安装 wcferry + wcfhttp

**Files:**
- Create: `C:\Users\24483\Desktop\qq聊天机器人\wcf-deps\requirements.txt`

- [ ] **Step 1：写 requirements.txt**

Create `C:\Users\24483\Desktop\qq聊天机器人\wcf-deps\requirements.txt`:

```text
# WeChatFerry 微信协议桥
# 适配 PC 微信 3.9.12.51
wcferry>=39.5.0
wcfhttp>=39.5.0
```

- [ ] **Step 2：在 venv 内安装**

Run（确保 venv 已激活）：
```powershell
cd "C:\Users\24483\Desktop\qq聊天机器人\wcf-deps"
.\venv\Scripts\Activate.ps1
pip install -i https://pypi.tuna.tsinghua.edu.cn/simple --upgrade -r requirements.txt
```

Expected: 看到 `Successfully installed wcferry-39.x.x wcfhttp-39.x.x ...`。  
如果 `pynng` 编译失败，确认 Python 版本是 3.10 或 3.11（不是 3.12+）。

- [ ] **Step 3：验证安装**

Run：
```powershell
pip list | Select-String "wcferry|wcfhttp"
wcfhttp --help
```

Expected: 列表里出现 wcferry 和 wcfhttp。`wcfhttp --help` 显示用法（含 `--host`, `--port`, `--cb` 参数）。

- [ ] **Step 4：检查点**

Run：`wcfhttp --help` 不报错；记录看到的可用参数（特别注意 `--cb` 或 `--callback` 之类的回调注册方式，后续 Task 0.6 会用到）。

---

### Task 0.3：下载 PC 微信 3.9.12.51 绿色版并放置

**Files:**
- Create: `C:\WeChat_for_bot\WeChat.exe`（及其同目录的 dll/资源文件）

- [ ] **Step 1：下载绿色版安装包**

打开 WCF 官方仓库 README 找下载链接：https://github.com/lich0821/WeChatFerry  
在 README 里搜"安装包"或"3.9.12.51"，下载它指向的网盘（蓝奏/百度/夸克）里的 3.9.12.51 **绿色版**（zip 或 7z 后缀，**不是 .exe 安装包**）。

或备用：https://github.com/tom-snow/wechat-windows-versions 这个仓库收录历史版本安装包。

> 注意：必须是 `3.9.12.51` 版本号，**不能是别的版本**（WCF v39.5.0 只适配这一个版本）。

- [ ] **Step 2：解压到独立目录**

Run：
```powershell
mkdir C:\WeChat_for_bot
# 把下载的压缩包解压到 C:\WeChat_for_bot\
# 解压后该目录应有 WeChat.exe 和一堆 dll/资源文件
Test-Path "C:\WeChat_for_bot\WeChat.exe"
```

Expected: 最后一行输出 `True`。

- [ ] **Step 3：首次启动验证（先不登录）**

Run：
```powershell
& "C:\WeChat_for_bot\WeChat.exe"
```

Expected: 弹出一个微信登录窗口，**和你日常 4.1 主号那个窗口是两个独立进程**（任务管理器里能看到两个 `WeChat.exe`，或图标双开）。**先关掉这个新弹的窗口，不要扫码登录**——等下一个 Task 准备好账号再登。

- [ ] **Step 4：检查点**

确认：
- `C:\WeChat_for_bot\WeChat.exe` 存在
- 启动它能弹出独立窗口
- 4.1 主号微信完全不受影响（它的窗口、聊天、登录态都正常）

---

### Task 0.4：处理"版本过低"提示（预防性步骤）

> 这步是预防：腾讯服务端有时会强制要求最新版本登录，会拒绝 3.9.12.51 的登录请求。常见的社区解决方案是用 hosts 屏蔽升级检查域名。

- [ ] **Step 1：备份 hosts**

Run（以管理员身份运行 PowerShell）：
```powershell
Copy-Item C:\Windows\System32\drivers\etc\hosts C:\Windows\System32\drivers\etc\hosts.bak.before_wcf
```

Expected: 不报错。

- [ ] **Step 2：追加屏蔽条目到 hosts**

以管理员身份打开记事本编辑 `C:\Windows\System32\drivers\etc\hosts`，追加：

```text
# === WeChatFerry low-version login workaround start ===
127.0.0.1 dns.weixin.qq.com
127.0.0.1 hkextshort.weixin.qq.com
127.0.0.1 dns.weixin.qq.com.cn
# === WeChatFerry low-version login workaround end ===
```

保存。

> 这些域名是微信用来检查版本的。屏蔽后 3.9.12.51 大概率能登。不影响主号 4.1（4.1 走的是别的接口）。

- [ ] **Step 3：刷新 DNS 缓存**

Run：
```powershell
ipconfig /flushdns
```

Expected: `Successfully flushed the DNS Resolver Cache.`

- [ ] **Step 4：检查点**

Run：
```powershell
Get-Content C:\Windows\System32\drivers\etc\hosts | Select-String "weixin"
```

Expected: 看到刚才追加的几行。

---

### Task 0.5：用机器人小号登录绿色版微信

**前置条件：** 你需要一个微信小号（白号）。建议是：注册 ≥ 半年、有过正常使用记录的号；不要用主号扫。

- [ ] **Step 1：主号加小号为好友**

用主号微信搜索小号微信号 → 添加好友 → 备注成"海棠"（小号也把主号备注成"风"）。

- [ ] **Step 2：启动绿色版微信，扫码登录小号**

Run：
```powershell
& "C:\WeChat_for_bot\WeChat.exe"
```

用小号的手机微信扫这个新弹出来的二维码 → 在手机上确认登录。

Expected: 绿色版微信进入聊天界面，左上角头像是小号的。

- [ ] **Step 3：发一条手动测试消息（绕过机器人）**

在绿色版微信里手动给主号发"绿色版连接测试"。  
然后用主号回复"收到"。

Expected: 双向收发正常，确认这个 3.9.12.51 实例和腾讯服务端连得上。

- [ ] **Step 4：记录小号 wxid（后续配置要用）**

打开绿色版微信 → 点自己的头像 → 看微信号下方的"微信ID"或直接的 wxid。  
**也可以在 Task 0.6 wcfhttp 跑起来后用 `GET /selfinfo` 获取。**

记下：小号 wxid = `_______`（待 Task 0.6 填）

- [ ] **Step 5：检查点**

- 绿色版微信能登录、能收发消息
- 主号 4.1 不受影响

---

### Task 0.6：启动 wcfhttp 并验证「主动发送」能力

**Files:**
- Create: `C:\Users\24483\Desktop\qq聊天机器人\wcf-deps\_start_wcfhttp.bat`

- [ ] **Step 1：写启动脚本**

Create `C:\Users\24483\Desktop\qq聊天机器人\wcf-deps\_start_wcfhttp.bat`:

```bat
@echo off
title wcfhttp
cd /d "%~dp0"
call .\venv\Scripts\activate.bat
echo === Starting wcfhttp ===
echo NOTE: WeChat 3.9.12.51 must be running and logged in BEFORE this script.
wcfhttp --host 0.0.0.0 --port 9999 --cb http://127.0.0.1:9998/wcf-callback
pause
```

> `--cb` 是 wcfhttp 注册的回调地址：wcfhttp 收到微信消息后会 POST 到这个 URL。`9998` 是我们的 wcf-bridge 插件后续要监听的端口（M1 实现）。M0 阶段还没监听这个端口，wcfhttp 可能会日志报"回调失败"，**不影响主动发送测试**。

- [ ] **Step 2：先确认绿色版微信在登录态**

打开任务管理器，确认 `C:\WeChat_for_bot\WeChat.exe` 进程在跑。如果不在，先 `& "C:\WeChat_for_bot\WeChat.exe"` 启动并扫码。

- [ ] **Step 3：启动 wcfhttp**

双击 `wcf-deps\_start_wcfhttp.bat` 或：
```powershell
cd "C:\Users\24483\Desktop\qq聊天机器人\wcf-deps"
.\_start_wcfhttp.bat
```

Expected: 控制台输出类似：
```
INFO ... wcferry init ok
INFO ... start http server on 0.0.0.0:9999
INFO ... self_wxid=wxid_xxxxxxxxxx
```

如果输出 `init failed` 或 `WX_INIT_SDK_ERROR`，最常见原因：
- 绿色版微信没启动 → 启动后重来
- 360/Defender 杀了 sdk.dll → 把 `wcf-deps\venv\Lib\site-packages\wcferry\` 加入杀毒白名单
- 版本不是 3.9.12.51 → 确认版本号

记下 self_wxid（这就是小号的 wxid）= `wxid_xxxxxxxxxx`

- [ ] **Step 4：用 curl 测试发送文字消息**

> **新开一个 PowerShell 窗口**（保留 wcfhttp 那个窗口运行）。

先用 wcfhttp 自带 swagger UI 确认接口：浏览器打开 `http://127.0.0.1:9999/docs`（FastAPI 自动生成的 OpenAPI 文档）。

记录：发送文字的 endpoint、请求体格式（不同 wcfhttp 版本可能略有差异）。**典型格式**：
```
POST http://127.0.0.1:9999/text
Content-Type: application/json
{
  "msg": "Hello from wcfhttp",
  "receiver": "wxid_风的wxid",
  "aters": ""
}
```

> `receiver` 怎么填？需要先获取主号的 wxid：在绿色版微信里和主号有过聊天后，调 `GET http://127.0.0.1:9999/contacts` 或 `GET /msgs` 即可看到对方的 wxid。

```powershell
# 拿联系人列表（找主号的 wxid）
Invoke-RestMethod -Uri "http://127.0.0.1:9999/contacts" -Method Get | ConvertTo-Json -Depth 5
```

从输出里找到主号的 wxid（用主号微信名/备注辨认）。

```powershell
# 发文字给主号
$body = @{
  msg = "Hello from wcfhttp"
  receiver = "wxid_主号的wxid_这里换成你查到的"
  aters = ""
} | ConvertTo-Json

Invoke-RestMethod -Uri "http://127.0.0.1:9999/text" -Method Post -Body $body -ContentType "application/json"
```

Expected: 主号微信收到"Hello from wcfhttp" 这条消息（看起来是小号发来的）。

> 如果 endpoint 不是 `/text`，按 swagger UI 显示的为准。常见替代：`/v1/send-text`、`/sendmsg`。文档说啥就用啥。

- [ ] **Step 5：记录信息（写到本任务的笔记）**

更新 `wcf-deps\README.md`（如果还没有就新建）：

```markdown
# wcf-deps 笔记

## 实际验证的 wcfhttp API endpoints

- 发送文字：`POST /<填实际路径>` 
  请求体格式：`<填实际格式>`
- 联系人列表：`GET /<填实际路径>`
- 自身信息：`GET /<填实际路径>`

## 关键 wxid

- 小号（机器人）：`wxid_xxxxxxxxxxx`
- 主号（风）：`wxid_yyyyyyyyyyy`

## 实际遇到的坑

- <填遇到的、解决的问题>
```

- [ ] **Step 6：检查点**

- wcfhttp 进程在运行
- 通过 curl 能让小号发文字到主号
- README 里记录了实际的 API 路径和 wxid

---

### Task 0.7：验证 webhook 接收能力（用临时 HTTP 服务器）

**目的**：在写 wcf-bridge 之前，先用一个最简单的 HTTP 服务器验证 wcfhttp 的回调推送格式，避免插件代码 debug 时还要猜消息体长什么样。

**Files:**
- Create: `C:\Users\24483\Desktop\qq聊天机器人\wcf-deps\_test_webhook.py`

- [ ] **Step 1：写临时 webhook 接收器**

Create `C:\Users\24483\Desktop\qq聊天机器人\wcf-deps\_test_webhook.py`:

```python
"""临时 webhook 接收器：把 wcfhttp 推送的所有消息打印出来。
用于验证回调格式，调通后即可删除。
"""
import json
from http.server import BaseHTTPRequestHandler, HTTPServer

class Handler(BaseHTTPRequestHandler):
    def do_POST(self):
        length = int(self.headers.get("Content-Length", 0))
        body = self.rfile.read(length).decode("utf-8")
        print("=" * 60)
        print(f"PATH: {self.path}")
        try:
            data = json.loads(body)
            print(json.dumps(data, ensure_ascii=False, indent=2))
        except Exception:
            print(body)
        print("=" * 60, flush=True)
        self.send_response(200)
        self.end_headers()
        self.wfile.write(b'{"ok":true}')

    def log_message(self, *args):
        pass  # silence noisy logs

if __name__ == "__main__":
    HTTPServer(("127.0.0.1", 9998), Handler).serve_forever()
```

- [ ] **Step 2：启动 webhook 接收器**

新开一个 PowerShell 窗口（保留 wcfhttp 那个继续跑）：
```powershell
cd "C:\Users\24483\Desktop\qq聊天机器人\wcf-deps"
.\venv\Scripts\Activate.ps1
python _test_webhook.py
```

Expected: 窗口什么都不输出（在等连接）。

- [ ] **Step 3：在主号上给小号发一条消息**

用主号微信给小号发"测试 webhook"。

Expected: `_test_webhook.py` 窗口打印一段 JSON，类似：
```json
{
  "id": 1234567890,
  "type": 1,
  "ts": 1716284800,
  "roomid": "",
  "content": "测试 webhook",
  "sender": "wxid_主号wxid",
  "is_group": false,
  "is_self": false,
  ...
}
```

字段名可能略有差异，**记录实际看到的字段**。

- [ ] **Step 4：测多种消息类型**

主号给小号分别发：
- 一条文字（已做）
- 一张图片
- 一段语音（按住录音）
- 一个 emoji 表情

每条都看 webhook 打印的 JSON，记录：
- `type` 字段的值（不同消息类型对应什么数字？1=文字、3=图片、34=语音 是 WCF 的常见映射，但以实际为准）
- 图片消息里文件路径在哪个字段（常见是 `extra` 或 `image_path`）
- 语音消息里 SILK 文件路径在哪个字段

- [ ] **Step 5：更新 `wcf-deps\README.md`**

把回调消息的字段含义补充进去：

```markdown
## webhook 回调消息格式

POST `/wcf-callback`，body 是 JSON：

| 字段 | 含义 | 示例 |
|------|------|------|
| `id` | 消息 ID | 1234567890 |
| `type` | 消息类型 | 1=文字, 3=图片, 34=语音, ... |
| `sender` | 发送者 wxid | wxid_xxx |
| `roomid` | 群 ID（私聊为空字符串） | "" or "12345@chatroom" |
| `content` | 文字内容（图片/语音为空或描述） | "你好" |
| `extra` | 媒体文件本地路径（图片/语音/文件） | "C:\\WeChat_for_bot\\Documents\\..." |
| ... | ... | ... |
```

- [ ] **Step 6：停止 webhook 接收器**

`Ctrl+C` 停掉 `_test_webhook.py`。**不要停 wcfhttp。**

- [ ] **Step 7：检查点**

`wcf-deps\README.md` 包含真实的 wcfhttp endpoint 信息和 webhook 消息字段表。Task M0 完成。

---

## Phase M1：wcf-bridge 插件 + 基础文字闭环

### Task 1.1：研究现有插件模式（只读任务，不写代码）

**Files:** 无新建/修改，只读

- [ ] **Step 1：读 openclaw-weixin 插件入口**

Read 这几个文件，理解 `OpenClawPluginApi` 接口和 `ChannelPlugin` 应有的形状：
- `C:\Users\24483\Desktop\qq聊天机器人\clawdbot-2026.1.24\extensions\openclaw-weixin\index.ts`（27 行，最简模板）
- `C:\Users\24483\Desktop\qq聊天机器人\clawdbot-2026.1.24\extensions\openclaw-weixin\openclaw.plugin.json`
- `C:\Users\24483\Desktop\qq聊天机器人\clawdbot-2026.1.24\extensions\openclaw-weixin\package.json`
- `C:\Users\24483\Desktop\qq聊天机器人\clawdbot-2026.1.24\extensions\openclaw-weixin\src\channel.ts`（452 行，看头部 100 行了解 ChannelPlugin 结构）

记下：
- 插件 default export 的形状（`{ id, name, description, configSchema, register(api) }`）
- `api.registerChannel({ plugin })` 怎么用
- `ChannelPlugin` 类型从哪里 import（应该是 `clawdbot/plugin-sdk`）

- [ ] **Step 2：读 qq 插件入口（更复杂的版本）**

Read：
- `C:\Users\24483\Desktop\qq聊天机器人\clawdbot-2026.1.24\extensions\qq\index.ts`（也是约 20 行）
- `C:\Users\24483\Desktop\qq聊天机器人\clawdbot-2026.1.24\extensions\qq\package.json`
- `C:\Users\24483\Desktop\qq聊天机器人\clawdbot-2026.1.24\extensions\qq\src\runtime.ts`（runtime singleton 模式）
- `C:\Users\24483\Desktop\qq聊天机器人\clawdbot-2026.1.24\extensions\qq\src\config.ts`（配置 schema 模式）

记下：
- `setQQRuntime(api.runtime)` 的模式（runtime singleton）
- 配置 schema 是怎么用 zod 定义的
- `ChannelPlugin` 的 `start` / `stop` / `deliver` 这些 hooks 都是怎么实现的

- [ ] **Step 3：找 ChannelPlugin 类型定义**

Run：
```powershell
ls "C:\Users\24483\Desktop\qq聊天机器人\clawdbot-2026.1.24\node_modules\clawdbot\plugin-sdk\" 2>$null
ls "C:\Users\24483\Desktop\qq聊天机器人\clawdbot-2026.1.24\extensions\qq\node_modules\clawdbot\plugin-sdk\" 2>$null
```

找到 plugin-sdk 后 read 它的 `index.d.ts` 或 `channel.d.ts`，看 `ChannelPlugin` 的完整接口定义。

记下：
- `ChannelPlugin` 必须实现哪些方法（典型：`start({ cfg, account })`, `stop({ account })`, `deliver({ payload })`）
- 入站消息怎么投递到 Gateway：是 `runtime.channel.dispatch.fromUser(...)` 还是别的方式？看 qq 或 openclaw-weixin 的 channel.ts 里的实际调用。
- 出站消息怎么处理 ReplyPayload

- [ ] **Step 4：检查点**

你应该能回答：
- 我们的 `wcf-bridge/index.ts` 模板长什么样？
- ChannelPlugin 必须实现的方法名是什么？
- 入站消息投递到 Gateway 的 API 是什么？

把答案写在 `wcf-deps\README.md` 的"插件 SDK 笔记"章节。如果哪一项答不上来，回到 Step 1-3 再读一遍 channel.ts。

---

### Task 1.2：创建 wcf-bridge 插件骨架（不含业务逻辑）

**Files:**
- Create: `clawdbot-2026.1.24\extensions\wcf-bridge\package.json`
- Create: `clawdbot-2026.1.24\extensions\wcf-bridge\openclaw.plugin.json`
- Create: `clawdbot-2026.1.24\extensions\wcf-bridge\clawdbot.plugin.json`
- Create: `clawdbot-2026.1.24\extensions\wcf-bridge\index.ts`
- Create: `clawdbot-2026.1.24\extensions\wcf-bridge\src\channel.ts`（占位）
- Create: `clawdbot-2026.1.24\extensions\wcf-bridge\src\runtime.ts`
- Create: `clawdbot-2026.1.24\extensions\wcf-bridge\src\config.ts`
- Create: `clawdbot-2026.1.24\extensions\wcf-bridge\README.md`

- [ ] **Step 1：创建插件目录**

Run：
```powershell
mkdir "C:\Users\24483\Desktop\qq聊天机器人\clawdbot-2026.1.24\extensions\wcf-bridge\src"
```

- [ ] **Step 2：写 package.json**

Create `clawdbot-2026.1.24\extensions\wcf-bridge\package.json`:

```json
{
  "name": "@openclaw/wcf-bridge",
  "version": "0.1.0",
  "type": "module",
  "description": "WeChat channel via WeChatFerry HTTP bridge (wcfhttp)",
  "openclaw": {
    "extensions": [
      "./index.ts"
    ]
  },
  "dependencies": {
    "zod": "^4.3.6"
  },
  "devDependencies": {
    "clawdbot": "*",
    "typescript": "^5.9.3"
  }
}
```

- [ ] **Step 3：写 openclaw.plugin.json**

Create `clawdbot-2026.1.24\extensions\wcf-bridge\openclaw.plugin.json`:

```json
{
  "id": "wcf-bridge",
  "channels": ["wechat"],
  "configSchema": {
    "type": "object",
    "additionalProperties": false,
    "properties": {
      "wcfhttp": {
        "type": "object",
        "properties": {
          "baseUrl": { "type": "string" },
          "webhookPort": { "type": "number" }
        }
      },
      "myWxid": { "type": "string" },
      "rateLimitMs": { "type": "number" },
      "maxMessageLength": { "type": "number" }
    }
  }
}
```

- [ ] **Step 4：写 clawdbot.plugin.json**

Create `clawdbot-2026.1.24\extensions\wcf-bridge\clawdbot.plugin.json`:

```json
{
  "id": "wcf-bridge",
  "name": "WeChat (WCF)",
  "description": "WeChat channel via WeChatFerry HTTP bridge (3.9.12.51)"
}
```

- [ ] **Step 5：写 runtime singleton**

Create `clawdbot-2026.1.24\extensions\wcf-bridge\src\runtime.ts`:

```typescript
import type { OpenClawRuntime } from "clawdbot/plugin-sdk";

let _runtime: OpenClawRuntime | null = null;

export function setWcfBridgeRuntime(runtime: OpenClawRuntime): void {
  _runtime = runtime;
}

export function getWcfBridgeRuntime(): OpenClawRuntime {
  if (!_runtime) {
    throw new Error("[wcf-bridge] runtime not set. register() must be called first.");
  }
  return _runtime;
}
```

> 如果 Task 1.1 发现 `OpenClawRuntime` 的实际类型名不一样（比如 `OpenClawRuntimeApi`、`PluginRuntime`），改成实际的名字。**参照 qq/src/runtime.ts 的 import 路径和类型名。**

- [ ] **Step 6：写 config schema**

Create `clawdbot-2026.1.24\extensions\wcf-bridge\src\config.ts`:

```typescript
import { z } from "zod";

export const WcfBridgeConfigSchema = z.object({
  wcfhttp: z.object({
    baseUrl: z.string().url().default("http://127.0.0.1:9999"),
    webhookPort: z.number().int().positive().default(9998),
  }).default({}),
  myWxid: z.string().default(""),
  rateLimitMs: z.number().int().nonnegative().default(1000),
  maxMessageLength: z.number().int().positive().default(2000),
});

export type WcfBridgeConfig = z.infer<typeof WcfBridgeConfigSchema>;
```

- [ ] **Step 7：写最小 channel.ts（占位实现，仅打印日志）**

Create `clawdbot-2026.1.24\extensions\wcf-bridge\src\channel.ts`:

```typescript
import type { ChannelPlugin } from "clawdbot/plugin-sdk";
import { getWcfBridgeRuntime } from "./runtime.js";

export const wechatChannel: ChannelPlugin = {
  id: "wechat",
  label: "WeChat (WCF)",

  async start({ cfg, account }) {
    console.log("[wcf-bridge] start called", { accountId: account?.accountId });
    // 真正的启动逻辑在 Task 1.6+ 实现
  },

  async stop({ account }) {
    console.log("[wcf-bridge] stop called", { accountId: account?.accountId });
  },

  async deliver({ payload }) {
    console.log("[wcf-bridge] deliver called (no-op stub)", { to: payload?.to });
  },
};
```

> 如果 Task 1.1 发现 `ChannelPlugin` 的实际方法签名不一样（比如 `start` 不接收 `{ cfg, account }`），按实际签名改。参考 qq 和 openclaw-weixin 里 channel.ts 的 export 语句和方法定义。

- [ ] **Step 8：写 index.ts**

Create `clawdbot-2026.1.24\extensions\wcf-bridge\index.ts`:

```typescript
import type { OpenClawPluginApi } from "clawdbot/plugin-sdk";
import { buildChannelConfigSchema } from "clawdbot/plugin-sdk";

import { wechatChannel } from "./src/channel.js";
import { WcfBridgeConfigSchema } from "./src/config.js";
import { setWcfBridgeRuntime } from "./src/runtime.js";

const plugin = {
  id: "wcf-bridge",
  name: "WeChat (WCF)",
  description: "WeChat channel via WeChatFerry HTTP bridge (PC WeChat 3.9.12.51)",
  configSchema: buildChannelConfigSchema(WcfBridgeConfigSchema),
  register(api: OpenClawPluginApi) {
    if (!api?.runtime) {
      throw new Error("[wcf-bridge] api.runtime is not available in register()");
    }
    setWcfBridgeRuntime(api.runtime);
    api.registerChannel({ plugin: wechatChannel });
  },
};

export default plugin;
```

> 如果 `buildChannelConfigSchema` 不存在（qq 用的是 `emptyPluginConfigSchema()`、openclaw-weixin 用的是 `buildChannelConfigSchema(...)`），按 plugin-sdk 实际导出的名字来。

- [ ] **Step 9：写 README.md**

Create `clawdbot-2026.1.24\extensions\wcf-bridge\README.md`:

```markdown
# wcf-bridge

WeChat channel plugin for Gateway, using WeChatFerry + wcfhttp as the protocol bridge.

## Requires

- PC WeChat 3.9.12.51 (绿色版 recommended，避免污染主号微信)
- Python 3.10/3.11
- wcferry + wcfhttp (`pip install wcferry wcfhttp`)
- wcfhttp 在端口 9999 监听，回调到 `http://127.0.0.1:9998/wcf-callback`

## Architecture

```
PC WeChat 3.9.12.51 (注入)
  ↕ Hook (sdk.dll)
wcfhttp (Python sidecar, 端口 9999)
  ↕ HTTP webhook（9998 ← wcfhttp 推送）+ HTTP API（9999 ← Gateway 发送）
wcf-bridge (本插件)
  ↕ Gateway 内部 channel API
Gateway
```

## TODO

- [x] M1: 文字收发 + 基础闭环
- [ ] M2: 图片 + 表情包
- [ ] M3: 语音 ASR
- [ ] M4: 管理面板集成
- [ ] M5: 文档 + 一键启动
```

- [ ] **Step 10：检查点**

Run：
```powershell
ls "C:\Users\24483\Desktop\qq聊天机器人\clawdbot-2026.1.24\extensions\wcf-bridge"
ls "C:\Users\24483\Desktop\qq聊天机器人\clawdbot-2026.1.24\extensions\wcf-bridge\src"
```

Expected: 看到 package.json / openclaw.plugin.json / clawdbot.plugin.json / index.ts / src / README.md。  
src 目录里有 channel.ts / runtime.ts / config.ts。

---

### Task 1.3：让 Gateway 加载 wcf-bridge（暂不启用，先确认能被发现）

**Files:**
- Modify: `.clawdbot-dev\clawdbot.json`（仅在 plugins.entries 里加一条 wcf-bridge，先 enabled: false）

- [ ] **Step 1：先备份 clawdbot.json**

Run：
```powershell
Copy-Item "C:\Users\24483\Desktop\qq聊天机器人\.clawdbot-dev\clawdbot.json" "C:\Users\24483\Desktop\qq聊天机器人\.clawdbot-dev\clawdbot.json.bak.before_wcf"
```

- [ ] **Step 2：在 plugins.entries 加 wcf-bridge 配置**

读 `.clawdbot-dev\clawdbot.json`，找到 `plugins.entries` 节（第 282-290 行左右，紧邻 `qq` 和 `openclaw-weixin`）。

修改前（参考）：
```json
"entries": {
  "qq": { "enabled": true },
  "openclaw-weixin": { "enabled": true }
}
```

修改后：
```json
"entries": {
  "qq": { "enabled": true },
  "openclaw-weixin": { "enabled": true },
  "wcf-bridge": {
    "enabled": false,
    "wcfhttp": {
      "baseUrl": "http://127.0.0.1:9999",
      "webhookPort": 9998
    },
    "myWxid": "",
    "rateLimitMs": 1000,
    "maxMessageLength": 2000
  }
}
```

> **现在 wcf-bridge 还是 disabled。** 这一步只是把配置块加进去，先确认 Gateway 能识别这个插件名。

- [ ] **Step 3：启动 Gateway 看日志**

新开 PowerShell（保留 wcfhttp 那个继续跑）：
```powershell
cd "C:\Users\24483\Desktop\qq聊天机器人\clawdbot-2026.1.24"
node dist/entry.js gateway --dev
```

Expected: Gateway 启动日志里能看到 `wcf-bridge`（可能写 "loaded but disabled" 或类似措辞）。**关键看有没有 import/parse 报错**：如果 wcf-bridge 的 TS 写错了，Gateway 加载阶段就会失败。

- [ ] **Step 4：处理常见加载错误**

如果看到 `Cannot find module 'clawdbot/plugin-sdk'` 之类的错：
- 检查 `extensions/wcf-bridge/package.json` 的 `devDependencies.clawdbot` 是否是 `"*"`（其他插件就是这样）
- 看 qq 或 openclaw-weixin 怎么解析这个依赖：可能需要 `cd clawdbot-2026.1.24 && pnpm install` 或类似命令重新安装依赖。运行：
  ```powershell
  cd "C:\Users\24483\Desktop\qq聊天机器人\clawdbot-2026.1.24"
  # 如果有 pnpm-lock.yaml 用 pnpm，否则 npm
  Test-Path pnpm-lock.yaml
  ```
  - 如果输出 True：`pnpm install`（先确认 pnpm 已装：`pnpm --version`）
  - 否则：`npm install`

如果看到 TypeScript 类型错误（`Type X is not assignable to Y`）：
- 回到 Task 1.1 重读 plugin-sdk 的实际类型定义
- 按真实类型签名调整 wcf-bridge 的代码

- [ ] **Step 5：检查点**

Gateway 启动成功，日志里看到 wcf-bridge 这个名字（disabled 状态），没有 parse/import 报错。  
QQ 端正常工作（用主号 QQ 发条消息验证海棠还能回）。

---

### Task 1.4：实现 wcfhttp HTTP 客户端封装

**Files:**
- Create: `clawdbot-2026.1.24\extensions\wcf-bridge\src\wcf-client.ts`
- Create: `clawdbot-2026.1.24\extensions\wcf-bridge\src\types.ts`

- [ ] **Step 1：写消息类型定义**

Create `clawdbot-2026.1.24\extensions\wcf-bridge\src\types.ts`:

```typescript
/** wcfhttp 推过来的入站消息（字段以 Task 0.7 实际验证的为准） */
export interface WcfInboundMessage {
  id: number;
  type: number;          // 1=text, 3=image, 34=voice, 49=share, ...
  ts: number;            // 秒级时间戳
  roomid: string;        // 群 ID，私聊时为空
  content: string;       // 文字内容（图片/语音此处通常为空或描述）
  sender: string;        // 发送者 wxid
  sign?: string;         // 签名（如有）
  thumb?: string;        // 缩略图路径（如有）
  extra?: string;        // 媒体文件本地路径（图片/语音/文件）
  xml?: string;          // XML 原文（卡片/分享类）
  is_group?: boolean;
  is_self?: boolean;
}

export const WCF_MSG_TYPE = {
  TEXT: 1,
  IMAGE: 3,
  VOICE: 34,
  VIDEO: 43,
  EMOJI: 47,
  FILE: 49,
} as const;
```

> 如果 Task 0.7 实际看到的字段名/类型和这里不一样，**以实际为准**修改。

- [ ] **Step 2：写 wcf-client.ts**

Create `clawdbot-2026.1.24\extensions\wcf-bridge\src\wcf-client.ts`:

```typescript
/**
 * wcfhttp HTTP 客户端封装。
 * 只暴露 wcf-bridge 需要的方法，与 wcfhttp 的实际 API 一一对应。
 *
 * 实际 endpoint 见 Task 0.7 的 swagger 验证。下面是基于 wcfhttp v39.5.x 的典型路径，
 * 如不匹配需要按实际改。
 */
export class WcfClient {
  constructor(private baseUrl: string) {
    this.baseUrl = baseUrl.replace(/\/$/, "");
  }

  /** 发送文字消息。aters 为空表示不 @ 任何人；群里 @ 时填被 @ 的 wxid，逗号分隔。 */
  async sendText(receiver: string, msg: string, aters: string = ""): Promise<void> {
    const url = `${this.baseUrl}/text`;
    const resp = await fetch(url, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ msg, receiver, aters }),
    });
    if (!resp.ok) {
      const text = await resp.text().catch(() => "");
      throw new Error(`wcfhttp sendText failed: ${resp.status} ${text}`);
    }
  }

  /** 获取自身 wxid。 */
  async selfWxid(): Promise<string> {
    const url = `${this.baseUrl}/selfwxid`;
    const resp = await fetch(url);
    if (!resp.ok) throw new Error(`wcfhttp selfWxid failed: ${resp.status}`);
    const data = await resp.json() as { wxid?: string; data?: string };
    return data.wxid ?? data.data ?? "";
  }

  /** 检查 wcfhttp 是否在线。 */
  async ping(): Promise<boolean> {
    try {
      const resp = await fetch(`${this.baseUrl}/`);
      return resp.ok;
    } catch {
      return false;
    }
  }
}
```

> **重要：** 这些 endpoint 名字（`/text`, `/selfwxid`, `/`）需要和 Task 0.7 在 swagger UI 里看到的实际路径完全一致。如果实际是 `/v1/text` 或 `/sendmsg`，改这里。

- [ ] **Step 3：检查点**

文件存在，没有语法错误（你不会单独跑 tsc，但下一个 Task 启动 Gateway 时如果 TS 错会报）。

---

### Task 1.5：实现 webhook HTTP 服务器（接收 wcfhttp 推送）

**Files:**
- Create: `clawdbot-2026.1.24\extensions\wcf-bridge\src\http-server.ts`

- [ ] **Step 1：写 http-server.ts**

Create `clawdbot-2026.1.24\extensions\wcf-bridge\src\http-server.ts`:

```typescript
/**
 * Webhook HTTP 服务器：监听 wcfhttp 推送的入站消息。
 * 用 Node 内置 http 模块，避免引入新依赖。
 */
import { createServer, type Server, type IncomingMessage, type ServerResponse } from "node:http";
import type { WcfInboundMessage } from "./types.js";

export type InboundHandler = (msg: WcfInboundMessage) => Promise<void>;

export class WcfWebhookServer {
  private server: Server | null = null;
  private port: number;
  private path: string;
  private handler: InboundHandler;

  constructor(port: number, handler: InboundHandler, path: string = "/wcf-callback") {
    this.port = port;
    this.path = path;
    this.handler = handler;
  }

  async start(): Promise<void> {
    if (this.server) return;
    this.server = createServer(async (req: IncomingMessage, res: ServerResponse) => {
      if (req.method !== "POST" || req.url !== this.path) {
        res.statusCode = 404;
        res.end();
        return;
      }
      const chunks: Buffer[] = [];
      for await (const chunk of req) {
        chunks.push(chunk as Buffer);
      }
      const bodyStr = Buffer.concat(chunks).toString("utf-8");
      let msg: WcfInboundMessage;
      try {
        msg = JSON.parse(bodyStr) as WcfInboundMessage;
      } catch (e) {
        console.error("[wcf-bridge] webhook bad json:", bodyStr);
        res.statusCode = 400;
        res.end('{"ok":false,"error":"bad json"}');
        return;
      }
      // 立刻响应，handler 异步处理（避免 wcfhttp 长时间阻塞）
      res.statusCode = 200;
      res.end('{"ok":true}');
      this.handler(msg).catch((err) => {
        console.error("[wcf-bridge] inbound handler error:", err);
      });
    });
    return new Promise((resolve, reject) => {
      this.server!.once("error", reject);
      this.server!.listen(this.port, "127.0.0.1", () => {
        console.log(`[wcf-bridge] webhook listening on http://127.0.0.1:${this.port}${this.path}`);
        resolve();
      });
    });
  }

  async stop(): Promise<void> {
    if (!this.server) return;
    return new Promise((resolve, reject) => {
      this.server!.close((err) => (err ? reject(err) : resolve()));
      this.server = null;
    });
  }
}
```

- [ ] **Step 2：检查点**

文件存在，没有明显类型错误。

---

### Task 1.6：实现入站消息标准化（wcfhttp msg → Gateway message）

**Files:**
- Create: `clawdbot-2026.1.24\extensions\wcf-bridge\src\inbound.ts`

- [ ] **Step 1：写 inbound.ts（仅处理文字，M1 范围）**

Create `clawdbot-2026.1.24\extensions\wcf-bridge\src\inbound.ts`:

```typescript
/**
 * 入站消息处理：把 wcfhttp 推过来的 WcfInboundMessage
 * 转换成 Gateway 期望的格式并投递。
 *
 * 投递路径：runtime.channel.dispatch.fromUser(...) 或类似 API。
 * 具体函数名以 Task 1.1 在 plugin-sdk 看到的为准。
 */
import { getWcfBridgeRuntime } from "./runtime.js";
import { type WcfInboundMessage, WCF_MSG_TYPE } from "./types.js";

export async function handleInbound(msg: WcfInboundMessage, myWxid: string): Promise<void> {
  // 1) 忽略自己发的消息（避免回声循环）
  if (msg.is_self === true || msg.sender === myWxid) {
    return;
  }

  // 2) 群消息：M1 先不处理（spec §5 决策：暂不支持群聊）
  if (msg.is_group === true || (msg.roomid && msg.roomid.endsWith("@chatroom"))) {
    console.log("[wcf-bridge] inbound: skipping group message", { roomid: msg.roomid });
    return;
  }

  // 3) 仅处理文字消息（图片/语音留给 M2/M3）
  if (msg.type !== WCF_MSG_TYPE.TEXT) {
    console.log("[wcf-bridge] inbound: unsupported type for M1", { type: msg.type });
    return;
  }

  const text = (msg.content ?? "").trim();
  if (!text) {
    return;
  }

  const peer = msg.sender;  // 私聊：发送者 wxid 就是 peer
  console.log("[wcf-bridge] inbound text", { peer, text: text.slice(0, 100) });

  // 4) 投递到 Gateway
  const runtime = getWcfBridgeRuntime();
  // ⚠️ 下面的 API 名字以 Task 1.1 看到的为准。
  // qq 用的是 client.handleMessage → 然后内部走 dispatch，参考 qq/src/channel.ts 的 onMessage 路径。
  // openclaw-weixin 用的是 channel.dispatch.fromUser(...) 或类似。
  // 真实调用形如：
  await runtime.channel.dispatch.fromUser({
    channel: "wechat",
    accountId: "default",
    peer: { kind: "direct", id: peer },
    text,
    raw: msg,
    ts: msg.ts * 1000,
  });
}
```

> **CRITICAL：** `runtime.channel.dispatch.fromUser(...)` 这个调用是基于 SDK 命名习惯的猜测。**Task 1.1 读 qq/openclaw-weixin 的 channel.ts 时**，找到它们怎么把入站消息投递给 Gateway agent，照搬那个调用。如果它们用的是 callback / event emitter / api method，对应调整这里。

- [ ] **Step 2：检查点**

文件存在。M1 阶段 inbound 只处理文字，类型分发逻辑预留给 M2/M3。

---

### Task 1.7：实现出站文字发送

**Files:**
- Create: `clawdbot-2026.1.24\extensions\wcf-bridge\src\outbound.ts`

- [ ] **Step 1：写 outbound.ts**

Create `clawdbot-2026.1.24\extensions\wcf-bridge\src\outbound.ts`:

```typescript
/**
 * 出站消息处理：把 Gateway 给的 ReplyPayload 转换成 wcfhttp 调用。
 * M1 范围：只处理文字。图片/表情包/语音是 M2/M3。
 */
import { WcfClient } from "./wcf-client.js";
import type { WcfBridgeConfig } from "./config.js";

export class WcfOutbound {
  constructor(
    private client: WcfClient,
    private config: WcfBridgeConfig,
  ) {}

  /**
   * 切分长文本并按速率限制发送。
   * @param to 接收者 wxid
   * @param text 完整文本
   */
  async sendText(to: string, text: string): Promise<void> {
    const chunks = this.splitMessage(text, this.config.maxMessageLength);
    for (let i = 0; i < chunks.length; i++) {
      const chunk = chunks[i];
      if (!chunk.trim()) continue;
      console.log(`[wcf-bridge] outbound sendText to=${to} chunk=${i + 1}/${chunks.length} len=${chunk.length}`);
      await this.client.sendText(to, chunk);
      if (i < chunks.length - 1 && this.config.rateLimitMs > 0) {
        await this.sleep(this.config.rateLimitMs);
      }
    }
  }

  private splitMessage(text: string, maxLen: number): string[] {
    if (text.length <= maxLen) return [text];
    const chunks: string[] = [];
    let remaining = text;
    while (remaining.length > maxLen) {
      // 尽量在换行/句号处切，否则按字符切
      let cut = remaining.lastIndexOf("\n", maxLen);
      if (cut < maxLen * 0.5) cut = remaining.lastIndexOf("。", maxLen);
      if (cut < maxLen * 0.5) cut = maxLen;
      chunks.push(remaining.slice(0, cut));
      remaining = remaining.slice(cut).replace(/^\s+/, "");
    }
    if (remaining) chunks.push(remaining);
    return chunks;
  }

  private sleep(ms: number): Promise<void> {
    return new Promise((r) => setTimeout(r, ms));
  }
}
```

- [ ] **Step 2：检查点**

文件存在。

---

### Task 1.8：把 channel.ts 写完整（连接 inbound / outbound / webhook）

**Files:**
- Modify: `clawdbot-2026.1.24\extensions\wcf-bridge\src\channel.ts`

- [ ] **Step 1：用完整实现替换 Task 1.2 的占位 channel.ts**

Edit `clawdbot-2026.1.24\extensions\wcf-bridge\src\channel.ts`，整文件替换为：

```typescript
import type { ChannelPlugin, ReplyPayload } from "clawdbot/plugin-sdk";
import { getWcfBridgeRuntime } from "./runtime.js";
import { WcfBridgeConfigSchema, type WcfBridgeConfig } from "./config.js";
import { WcfClient } from "./wcf-client.js";
import { WcfWebhookServer } from "./http-server.js";
import { handleInbound } from "./inbound.js";
import { WcfOutbound } from "./outbound.js";

let webhookServer: WcfWebhookServer | null = null;
let wcfClient: WcfClient | null = null;
let outbound: WcfOutbound | null = null;
let resolvedConfig: WcfBridgeConfig | null = null;

export const wechatChannel: ChannelPlugin = {
  id: "wechat",
  label: "WeChat (WCF)",

  async start({ cfg, account }) {
    const channelCfg = cfg?.plugins?.entries?.["wcf-bridge"] ?? {};
    resolvedConfig = WcfBridgeConfigSchema.parse(channelCfg);
    const { wcfhttp, myWxid } = resolvedConfig;

    console.log("[wcf-bridge] start", {
      baseUrl: wcfhttp.baseUrl,
      webhookPort: wcfhttp.webhookPort,
      myWxid: myWxid || "(not configured, will auto-detect)",
    });

    wcfClient = new WcfClient(wcfhttp.baseUrl);

    // 1) 检查 wcfhttp 在线
    const alive = await wcfClient.ping();
    if (!alive) {
      throw new Error(
        `[wcf-bridge] wcfhttp not reachable at ${wcfhttp.baseUrl}. ` +
        `Make sure wcfhttp is running and WeChat 3.9.12.51 is logged in.`,
      );
    }

    // 2) 如果配置里没填 myWxid，自动获取
    let effectiveMyWxid = myWxid;
    if (!effectiveMyWxid) {
      try {
        effectiveMyWxid = await wcfClient.selfWxid();
        console.log(`[wcf-bridge] auto-detected myWxid=${effectiveMyWxid}`);
      } catch (e) {
        console.warn("[wcf-bridge] failed to auto-detect myWxid:", e);
      }
    }

    // 3) 启动 webhook 服务器
    webhookServer = new WcfWebhookServer(
      wcfhttp.webhookPort,
      (msg) => handleInbound(msg, effectiveMyWxid),
    );
    await webhookServer.start();

    // 4) outbound 实例
    outbound = new WcfOutbound(wcfClient, resolvedConfig);

    console.log("[wcf-bridge] ready");
  },

  async stop({ account }) {
    if (webhookServer) {
      await webhookServer.stop();
      webhookServer = null;
    }
    wcfClient = null;
    outbound = null;
    resolvedConfig = null;
    console.log("[wcf-bridge] stopped");
  },

  async deliver({ payload }: { payload: ReplyPayload }) {
    if (!outbound) {
      throw new Error("[wcf-bridge] deliver called before start");
    }
    const to = payload.to;  // 应该是接收者 wxid
    const text = payload.text ?? "";
    if (!to || !text) {
      console.warn("[wcf-bridge] deliver missing to or text", payload);
      return;
    }
    await outbound.sendText(to, text);
  },
};
```

> **重要适配点：**
> - `start({ cfg, account })` 和 `deliver({ payload })` 的参数形状必须和 Task 1.1 看到的 ChannelPlugin 接口完全一致。如果实际是 `start(ctx)` 或参数不同，按实际改。
> - `payload.to` 和 `payload.text` 是 ReplyPayload 的猜测字段。看 plugin-sdk 实际类型——可能是 `recipient` / `body` / `content`，按真实字段名改。
> - `cfg.plugins.entries["wcf-bridge"]` 这条获取配置的路径，参考 openclaw-weixin 的 channel.ts 里怎么取配置的。

- [ ] **Step 2：检查点**

文件存在，所有 import 路径正确。

---

### Task 1.9：启用 wcf-bridge 并联调启动

**Files:**
- Modify: `.clawdbot-dev\clawdbot.json`

- [ ] **Step 1：把 wcf-bridge.enabled 改为 true，把 openclaw-weixin.enabled 改为 false**

Edit `.clawdbot-dev\clawdbot.json` 的 `plugins.entries` 节：

修改前：
```json
"entries": {
  "qq": { "enabled": true },
  "openclaw-weixin": { "enabled": true },
  "wcf-bridge": { "enabled": false, ... }
}
```

修改后：
```json
"entries": {
  "qq": { "enabled": true },
  "openclaw-weixin": { "enabled": false },
  "wcf-bridge": {
    "enabled": true,
    "wcfhttp": {
      "baseUrl": "http://127.0.0.1:9999",
      "webhookPort": 9998
    },
    "myWxid": "<Task 0.5 拿到的小号 wxid>",
    "rateLimitMs": 1000,
    "maxMessageLength": 2000
  }
}
```

把 `<Task 0.5 拿到的小号 wxid>` 替换成实际值（如 `wxid_abc123def456`）。

- [ ] **Step 2：确认 wcfhttp + 绿色版微信都在跑**

任务管理器：看到 `WeChat.exe`（来自 `C:\WeChat_for_bot\`）和 `python.exe`（wcfhttp）。  
浏览器：`http://127.0.0.1:9999/docs` 能打开。

- [ ] **Step 3：重启 Gateway**

回到 Gateway 那个窗口（如果还跑着，`Ctrl+C` 停掉），然后：
```powershell
cd "C:\Users\24483\Desktop\qq聊天机器人\clawdbot-2026.1.24"
node dist/entry.js gateway --dev
```

Expected: 日志里看到：
- `[wcf-bridge] start { baseUrl: 'http://127.0.0.1:9999', webhookPort: 9998, myWxid: 'wxid_xxx' }`
- `[wcf-bridge] webhook listening on http://127.0.0.1:9998/wcf-callback`
- `[wcf-bridge] ready`

如果看到 `wcfhttp not reachable`：
- 确认 wcfhttp 在跑（`curl http://127.0.0.1:9999/` 看是否 200）
- 确认 Task 1.4 写的 endpoint 路径（`/`、`/selfwxid`、`/text`）和 swagger UI 显示的一致

如果看到 TypeScript 类型错（`Type X is not assignable to ChannelPlugin`）：
- 回到 Task 1.1，再次确认 `ChannelPlugin` 的实际方法签名
- 调整 Task 1.8 的 channel.ts 让方法签名匹配

- [ ] **Step 4：检查点**

Gateway 日志看到 `[wcf-bridge] ready`，没有异常。

---

### Task 1.10：开会话隔离 + 端到端测试

**Files:**
- Modify: `.clawdbot-dev\clawdbot.json`（agents.mode）

- [ ] **Step 1：开 per-channel-per-peer**

Edit `.clawdbot-dev\clawdbot.json`，找到 `agents` 节（不在 plugins 里），把 `mode` 字段改成或添加：

```json
"agents": {
  "mode": "per-channel-per-peer",
  ... (其他既有字段保留)
}
```

如果文件里完全没有 `agents.mode` 字段，在 `agents` 对象里加一行。**保持其他字段不变。**

- [ ] **Step 2：重启 Gateway**

Ctrl+C 停掉 Gateway，重新：
```powershell
cd "C:\Users\24483\Desktop\qq聊天机器人\clawdbot-2026.1.24"
node dist/entry.js gateway --dev
```

Expected: 启动正常，`[wcf-bridge] ready`。

- [ ] **Step 3：端到端测试（核心验收）**

用主号微信给小号发"在吗"。

Expected:
1. wcfhttp 控制台打印收到消息
2. Gateway 日志打印 `[wcf-bridge] inbound text { peer: 'wxid_主号', text: '在吗' }`
3. Gateway 调用 AI 模型（DeepSeek）生成回复（日志会显示）
4. Gateway 日志打印 `[wcf-bridge] outbound sendText to=wxid_主号 chunk=1/N`
5. 主号微信收到海棠风格的回复

- [ ] **Step 4：测试会话隔离**

在主号微信里说"我叫张三"。海棠应该有所回应。

然后回到主号 QQ，给海棠 QQ 号发"我叫什么名字？"

Expected: 海棠 QQ 不知道"张三"这个名字（因为 QQ 和微信的会话是隔离的）。

如果隔离不生效（QQ 端记得张三），检查 `agents.mode` 是否真的生效——重启 Gateway 前先备份/清空旧 session 文件：
```powershell
ls "C:\Users\24483\Desktop\qq聊天机器人\.clawdbot-dev\agents\dev\sessions\"
# 老 session 可能要清掉才能看到隔离效果
```

- [ ] **Step 5：检查点**

- 主号微信发文字 → 海棠回复
- 主号 QQ 发文字 → 海棠回复（QQ 端没坏）
- 两端会话独立，互不串话题

---

### Task 1.11：更新 HEARTBEAT.md 支持多通道

**Files:**
- Modify: `clawd-dev\HEARTBEAT.md`

- [ ] **Step 1：阅读现有 HEARTBEAT.md**

Read `C:\Users\24483\Desktop\qq聊天机器人\clawd-dev\HEARTBEAT.md`。

找到提及 `qq` 或 `[ADMIN_QQ]`（目标通道/目标人）的段落。

- [ ] **Step 2：把"目标 = qq"扩展为"目标可以是 qq 或 wechat"**

Edit `HEARTBEAT.md`：把原本写 `target: qq, to: [ADMIN_QQ]` 之类的内容改为多目标列表。

修改前（示例，实际行可能不同）：
```
心跳目标: qq / [ADMIN_QQ]
```

修改后：
```
心跳目标（任选一个发，不要同时发）：
- qq / [ADMIN_QQ]（风的 QQ）
- wechat / <填风的微信 wxid，Task 0.7 拿到的>（风的微信）

每次心跳决策：基于"最近活跃的通道"或"最久没说话的通道"选一个。两边都久没回时优先 QQ。
```

> 具体改动以现有 HEARTBEAT.md 的写作风格为准，保持自然语言指令的风格，不要写成严格 JSON。

- [ ] **Step 3：检查点**

HEARTBEAT.md 里同时提到了 qq 和 wechat 两个通道。

---

### Task 1.12：更新 USER.md 加入风的微信 wxid

**Files:**
- Modify: `clawd-dev\USER.md`

- [ ] **Step 1：阅读现有 USER.md**

Read `C:\Users\24483\Desktop\qq聊天机器人\clawd-dev\USER.md`。

- [ ] **Step 2：在风的资料里加微信 wxid**

Edit `USER.md`，找到描述风的段落（"风"、"[ADMIN_QQ]"等关键词），在那里加入微信 wxid。

修改示例：
```markdown
## 风（好朋友）

- QQ：[ADMIN_QQ]
- 微信 wxid：<填 Task 0.7 拿到的主号 wxid>
- 关系：好朋友、什么都聊、不需要客气
```

保持原文风格。

- [ ] **Step 3：在 QQ 对话里发 `/newsession`，让人设刷新**

在主号 QQ 给海棠发 `/newsession`。  
然后发"我是谁？"——海棠应该回答"风"或类似。  
然后在主号微信也给海棠发"我是谁？"——海棠也应该认出"风"。

- [ ] **Step 4：检查点**

USER.md 包含风的微信 wxid。两个平台海棠都能认出风。

---

### Task 1.13：QQ 端回归测试

**Files:** 无

- [ ] **Step 1：QQ 文字聊天测试**

主号 QQ → 海棠 QQ 号 2736818737：发"今天天气真好"。

Expected: 海棠回复，回复风格自然，没有"我是 AI 助手"之类的 OOC。

- [ ] **Step 2：QQ 图片测试**

主号 QQ 发一张图给海棠。

Expected: 海棠能"看图说话"。

- [ ] **Step 3：QQ 表情包测试**

主号 QQ 发"今天好开心"，海棠回复时**应该会带 sticker**（之前 QQ 端工作正常的行为）。

Expected: 主号收到带表情包的回复。

- [ ] **Step 4：检查点**

QQ 端文字 + 图片 + 表情包 + 视觉 都没坏。  
如果有任何一项不工作，**立刻停下排查**——意味着新增的 wcf-bridge 或 `per-channel-per-peer` 模式影响了 QQ。

排查方向：
- 查 Gateway 日志看 QQ 那条路有没有报错
- 把 `agents.mode` 临时改回原值看 QQ 是否恢复
- 用 git diff 一样的方式比对 `clawdbot.json.bak.before_wcf` 和当前文件，看是不是改错了别的字段

---

### Task 1.14：长稳测试 + 调优

**Files:** 无

- [ ] **Step 1：连续聊天 10 个回合**

主号微信和海棠你来我往聊 10 个回合。每回合换一个话题。

观察：
- 是否有消息丢失
- 是否有回复延迟过长（>30s）
- 是否有重复回复
- wcfhttp / Gateway 控制台日志是否有 ERROR

- [ ] **Step 2：测试长消息**

主号微信发一长段（>500 字）给海棠，看回复是否能被正确分片发送。

观察：
- 海棠的长回复是否在主号侧正确收到
- 分片之间间隔合理（rateLimitMs 生效）
- 是否有任何片段被截断

- [ ] **Step 3：测试特殊字符**

发包含 emoji、换行、引号的消息：`你好\n"今天"` 之类。

观察：是否正确显示/回复。

- [ ] **Step 4：记录任何异常**

新建 `wcf-deps/known-issues.md`：

```markdown
# M1 已知问题

- <问题描述>: <复现步骤> / <临时绕过 / 待 M2-M5 修>
```

如果没有异常，写"暂无"。

- [ ] **Step 5：检查点**

连续聊天稳定，长消息和特殊字符无明显 bug。

---

### Task 1.15：M1 完工检查 + 文档同步

**Files:**
- Modify: `clawdbot-2026.1.24\extensions\wcf-bridge\README.md`（勾上 M1）

- [ ] **Step 1：勾上 M1 完成状态**

Edit `wcf-bridge/README.md` 的 TODO 列表：

```markdown
## TODO

- [x] M1: 文字收发 + 基础闭环
- [ ] M2: 图片 + 表情包
- [ ] M3: 语音 ASR
- [ ] M4: 管理面板集成
- [ ] M5: 文档 + 一键启动
```

- [ ] **Step 2：spec 里勾上 M1 验收标准的相关项**

Edit `docs\superpowers\specs\2026-05-21-wechat-via-wcferry-design.md` 的 §10 验收标准，勾选已完成的：

- [x] 主号微信发"在吗" → 海棠在 60 秒内回复
- [x] QQ 端所有原有功能不受影响
- [x] 用户日常微信 4.1.x 主号完全不受影响

剩余项目（图片/语音/表情包/心跳/面板/PROJECT.md）留给 M2-M5。

- [ ] **Step 3：在 wcf-deps/README.md 里写"如何启动整套"的速查**

把启动顺序整理出来：

```markdown
## 启动整套（M1 状态下）

1. 启动绿色版 PC 微信：`& "C:\WeChat_for_bot\WeChat.exe"`（已登录态会自动恢复）
2. 启动 wcfhttp：双击 `wcf-deps\_start_wcfhttp.bat`
3. 启动 Gateway：`cd clawdbot-2026.1.24 && node dist/entry.js gateway --dev`
4. （可选）启动管理面板：双击 `海棠管理面板.bat`

停止顺序反过来。
```

- [ ] **Step 4：M1 最终检查点**

回顾：
- 主号微信发字 → 海棠回字 ✓
- QQ 端没坏 ✓
- 主号 4.1 微信没受影响 ✓
- 文档同步 ✓

**M1 完工。下一个里程碑 (M2 图片 + 表情包) 需要新写一个计划文件。**

---

## 后续计划（不在本文件范围）

- **M2 计划**：图片接收（屏蔽 base64 / 视觉模型字节路径）、splitMessage 前图片分离、`resolveInlineStickers` 移植
- **M3 计划**：语音 ASR（SILK 提取 → MP3 → qwen-omni-turbo → 注入对话）
- **M4 计划**：管理面板新增 wcfhttp 启停 + 状态显示
- **M5 计划**：PROJECT.md 同步、一键启动 bat、清理废弃脚本

每个里程碑在前一个完工后单独写一份 plan 文件：
- `docs\superpowers\plans\2026-MM-DD-wechat-m2-images-stickers.md`
- `docs\superpowers\plans\2026-MM-DD-wechat-m3-voice-asr.md`
- `docs\superpowers\plans\2026-MM-DD-wechat-m4-admin-panel.md`
- `docs\superpowers\plans\2026-MM-DD-wechat-m5-docs-launcher.md`

---

## Self-Review 检查清单（写计划者用）

**1. 占位符扫描：**
- 没有 TBD / TODO / 待填（除"用户在 Task 0.5 填入实际 wxid"这类参数，是必要的人工填值）✓
- 没有"类似 Task N" / "适当的错误处理"等模糊指令 ✓
- 每个代码 step 都有完整代码块 ✓
- 命令都是具体可执行的 ✓

**2. 类型/方法名一致性：**
- `WcfClient.sendText(receiver, msg, aters)` 在 Task 1.4 定义，在 Task 1.7（outbound）的 `this.client.sendText(to, chunk)` 调用 — 注意：这里只传 2 个参数，第三个 `aters` 用默认值，OK ✓
- `WcfWebhookServer` 构造函数 (Task 1.5) `(port, handler, path)` 与 Task 1.8 调用 `new WcfWebhookServer(wcfhttp.webhookPort, (msg) => handleInbound(msg, effectiveMyWxid))` 一致（path 使用默认值）✓
- `handleInbound(msg, myWxid)` (Task 1.6) 与 Task 1.8 调用一致 ✓
- `WcfBridgeConfig` (Task 1.2 步骤 6) 与 Task 1.7 + 1.8 引用一致 ✓
- `WcfInboundMessage` (Task 1.4 步骤 1) 与 Task 1.5 / 1.6 引用一致 ✓
- `WCF_MSG_TYPE.TEXT` 在 Task 1.4 步骤 1 定义，Task 1.6 引用 ✓

**3. spec 覆盖：**
- §7 里程碑 0 → Phase M0（Tasks 0.1-0.7）✓
- §7 里程碑 1 → Phase M1（Tasks 1.1-1.15）✓
- §7 里程碑 2-5 → 显式声明在"后续计划"里 ✓
- §6.2 配置示例（webhookPort: 9998, baseUrl: ...）→ Task 1.3 写入，Task 1.9 启用 ✓
- §2.3 多版本共存方案 → Task 0.3 ✓
- §5 决策表"关闭 openclaw-weixin" → Task 1.9 ✓
- §5 决策表"per-channel-per-peer" → Task 1.10 ✓
- §6.4 USER.md 更新 → Task 1.12 ✓
- §6.3 HEARTBEAT.md 更新 → Task 1.11 ✓
- §8 风险 5（视觉模型字节路径）→ 留给 M2 ✓
- §8 风险 6（端口冲突）→ webhookPort 9998 是新引入的，与既有端口都不冲突 ✓

**4. 已知风险点显式标注：**
- "API endpoint 路径以 swagger UI 实际为准"在 Task 0.6 / 1.4 显式提醒 ✓
- "ChannelPlugin 方法签名以 plugin-sdk 实际为准"在 Task 1.1 / 1.2 / 1.8 显式提醒 ✓
- "ReplyPayload 字段名以实际为准"在 Task 1.8 显式提醒 ✓
- "runtime.channel.dispatch.fromUser 的真实 API 名以 qq/openclaw-weixin 的实际调用为准"在 Task 1.6 显式提醒 ✓

如果上面任何一项是 ✗，回到对应 Task 修。

