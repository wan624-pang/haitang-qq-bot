/**
 * 海棠 QQ机器人 - 管理面板后端
 * 启动: node server.js
 */

const http = require('http');
const https = require('https');
const fs = require('fs');
const path = require('path');
const { spawn } = require('child_process');
const url = require('url');
const crypto = require('crypto');

const CONFIG_PATH = path.join(__dirname, '.clawdbot-dev', 'clawdbot.json');
const STICKERS_DIR = path.join(__dirname, 'clawd-dev', 'stickers');
const STICKERS_JSON = path.join(STICKERS_DIR, 'stickers.json');
const AGENTS_MD_PATH = path.join(__dirname, 'clawd-dev', 'AGENTS.md');
const NAPCAT_WEBUI_CONFIG = path.join(__dirname, 'NapCat', 'napcat', 'config', 'webui.json');

const PORT = 9966;
const HOST = '127.0.0.1';

// ========== 工具目录 ==========
const TOOL_CATALOG = [
  { id: 'message', name: '消息发送', description: '发送QQ消息（必需，禁用将无法回复）', type: 'essential', tools: ['message'], estimatedTokens: 0 },
  { id: 'memory', name: '记忆系统', description: '检索和读取记忆文件，让AI能记住过去的事', type: 'recommended', tools: ['memory_search', 'memory_get'], estimatedTokens: 600 },
  { id: 'image', name: '图片处理', description: '处理和发送图片消息', type: 'recommended', tools: ['image'], estimatedTokens: 400 },
  { id: 'group:web', name: '网页搜索/抓取', description: '搜索互联网和抓取网页内容', type: 'optional', tools: ['web_search', 'web_fetch'], estimatedTokens: 800 },
  { id: 'group:fs', name: '文件读写', description: '读取、写入、编辑本地文件', type: 'optional', tools: ['read', 'write', 'edit', 'apply_patch'], estimatedTokens: 1200 },
  { id: 'group:runtime', name: '命令执行', description: '执行系统命令和管理进程', type: 'optional', tools: ['exec', 'process'], estimatedTokens: 900 },
  { id: 'group:sessions', name: '会话管理', description: '管理和操作多个会话', type: 'optional', tools: ['sessions_list', 'sessions_history', 'sessions_send', 'sessions_spawn', 'session_status'], estimatedTokens: 1000 },
  { id: 'browser', name: '浏览器', description: '使用无头浏览器浏览网页', type: 'optional', tools: ['browser'], estimatedTokens: 600 },
  { id: 'canvas', name: '画布', description: '创建和编辑画布内容', type: 'optional', tools: ['canvas'], estimatedTokens: 500 },
  { id: 'cron', name: '定时任务', description: '创建和管理定时执行的任务', type: 'optional', tools: ['cron'], estimatedTokens: 400 },
  { id: 'gateway', name: '网关管理', description: '管理网关配置和状态', type: 'optional', tools: ['gateway'], estimatedTokens: 500 },
  { id: 'agents_list', name: 'Agent列表', description: '查看和管理Agent列表', type: 'optional', tools: ['agents_list'], estimatedTokens: 300 },
  { id: 'nodes', name: '节点管理', description: '管理集群节点', type: 'optional', tools: ['nodes'], estimatedTokens: 300 },
];

// ========== 文件注册 ==========
const CLAWD_DEV = path.join(__dirname, 'clawd-dev');
const STATE_DEV = path.join(__dirname, '.clawdbot-dev');
const FILES = [
  { id: 'soul', name: '人格灵魂', file: 'SOUL.md', path: path.join(CLAWD_DEV, 'SOUL.md'), type: 'markdown', group: 'persona' },
  { id: 'identity', name: '角色身份', file: 'IDENTITY.md', path: path.join(CLAWD_DEV, 'IDENTITY.md'), type: 'markdown', group: 'persona' },
  { id: 'user', name: '用户关系', file: 'USER.md', path: path.join(CLAWD_DEV, 'USER.md'), type: 'markdown', group: 'persona' },
  { id: 'agents', name: '对话规则', file: 'AGENTS.md', path: path.join(CLAWD_DEV, 'AGENTS.md'), type: 'markdown', group: 'persona' },
  { id: 'heartbeat', name: '心跳规则', file: 'HEARTBEAT.md', path: path.join(CLAWD_DEV, 'HEARTBEAT.md'), type: 'markdown', group: 'persona' },
  { id: 'config', name: '主配置', file: 'clawdbot.json', path: path.join(STATE_DEV, 'clawdbot.json'), type: 'json', group: 'system' },
  { id: 'stickers', name: '表情包映射', file: 'stickers.json', path: path.join(CLAWD_DEV, 'stickers', 'stickers.json'), type: 'json', group: 'system' },
];

// ========== 进程管理 ==========
const services = {
  napcat: { proc: null, logs: [], status: 'stopped' },
  gateway: { proc: null, logs: [], status: 'stopped' },
};

const MAX_LOGS = 800;

function pushLog(name, text) {
  const lines = text.split('\n');
  for (const line of lines) {
    if (!line.trim()) continue;
    services[name].logs.push({ t: Date.now(), text: line });
  }
  if (services[name].logs.length > MAX_LOGS) {
    services[name].logs = services[name].logs.slice(-MAX_LOGS);
  }
}

async function startService(name) {
  const svc = services[name];
  if (svc.proc) return { ok: false, error: `${name} 已经在运行` };

  svc.logs = [];
  svc.status = 'starting';

  let proc;
  if (name === 'napcat') {
    const napcatDir = path.join(__dirname, 'NapCat', 'napcat');
    proc = spawn('cmd.exe', ['/c', path.join(napcatDir, 'launcher-user.bat'), '2736818737'], {
      cwd: napcatDir,
      stdio: ['ignore', 'pipe', 'pipe'],
    });
  } else {
    // ===== 启动前全面清理，防止各种启动失败 =====
    const stateDir = path.join(__dirname, '.clawdbot-dev');
    const gatewayPort = 18789;

    // 步骤1: 杀掉占用 Gateway 端口的残留进程（异步，不阻塞事件循环）
    const { exec } = require('child_process');
    await new Promise(resolve => {
      exec(`netstat -ano | findstr ":${gatewayPort} " | findstr "LISTENING"`, { encoding: 'utf-8', timeout: 5000 }, (err, stdout) => {
        if (!err && stdout) {
          const pids = [...new Set(stdout.trim().split('\n').map(line => line.trim().split(/\s+/).pop()).filter(p => p && p !== '0'))];
          let remaining = pids.length;
          if (remaining === 0) return resolve();
          for (const pid of pids) {
            exec(`taskkill /pid ${pid} /f /t`, { timeout: 5000 }, () => {
              pushLog(name, `[清理] 已终止占用端口 ${gatewayPort} 的残留进程: PID ${pid}`);
              if (--remaining === 0) resolve();
            });
          }
        } else {
          resolve();
        }
      });
    });

    // 步骤2: 清理残留 lock 文件
    try {
      const files = fs.readdirSync(stateDir);
      for (const f of files) {
        if (f.endsWith('.lock')) {
          fs.unlinkSync(path.join(stateDir, f));
          pushLog(name, '[清理] 已删除残留锁文件: ' + f);
        }
      }
    } catch (e) {}

    // 步骤3: 用本地构建版启动（含 QQ 插件）
    proc = spawn('node', ['dist/entry.js', 'gateway', '--dev'], {
      cwd: path.join(__dirname, 'clawdbot-2026.1.24'),
      env: { ...process.env, CLAWDBOT_STATE_DIR: stateDir },
      stdio: ['ignore', 'pipe', 'pipe'],
    });
  }

  proc.stdout.on('data', d => {
    pushLog(name, d.toString('utf-8'));
    if (svc.status === 'starting') svc.status = 'running';
  });
  proc.stderr.on('data', d => {
    pushLog(name, d.toString('utf-8'));
    if (svc.status === 'starting') svc.status = 'running';
  });
  proc.on('error', err => {
    svc.status = 'error';
    svc.proc = null;
    pushLog(name, `[错误] ${err.message}`);
  });
  proc.on('close', code => {
    svc.status = 'stopped';
    svc.proc = null;
    pushLog(name, `[进程已退出, code=${code}]`);
  });

  svc.proc = proc;
  // 给一点时间让进程启动
  setTimeout(() => { if (svc.status === 'starting') svc.status = 'running'; }, 2000);

  return { ok: true };
}

function stopService(name) {
  const svc = services[name];
  if (!svc.proc) return { ok: false, error: `${name} 没有在运行` };

  const pid = svc.proc.pid;
  try {
    // Windows 下需要 taskkill /T 杀掉子进程树
    spawn('taskkill', ['/pid', String(pid), '/f', '/t'], { stdio: 'ignore' });
  } catch (e) {
    svc.proc.kill();
  }

  svc.proc = null;
  svc.status = 'stopped';
  pushLog(name, '[已手动停止]');
  return { ok: true };
}

// ========== HTTP 工具函数 ==========
function readBody(req) {
  const MAX_BODY = 10 * 1024 * 1024; // 10MB
  return new Promise((resolve, reject) => {
    const chunks = [];
    let size = 0;
    req.on('data', c => {
      size += c.length;
      if (size > MAX_BODY) { req.destroy(); reject(new Error('请求体超过10MB限制')); return; }
      chunks.push(c);
    });
    req.on('end', () => {
      try { resolve(JSON.parse(Buffer.concat(chunks).toString('utf-8'))); }
      catch (e) { reject(e); }
    });
    req.on('error', reject);
  });
}

function json(res, data, status = 200) {
  res.writeHead(status, {
    'Content-Type': 'application/json; charset=utf-8',
    'Cache-Control': 'no-cache',
  });
  res.end(JSON.stringify(data));
}

// ========== HTTP 服务器 ==========
const server = http.createServer(async (req, res) => {
  try {
    const parsed = url.parse(req.url, true);
    const p = parsed.pathname;

    // 静态文件: index.html
    if (p === '/' || p === '/index.html') {
      const html = fs.readFileSync(path.join(__dirname, 'index.html'), 'utf-8');
      res.writeHead(200, { 'Content-Type': 'text/html; charset=utf-8' });
      return res.end(html);
    }

    // === API: 文件列表 ===
    if (p === '/api/files') {
      return json(res, FILES.map(f => ({ id: f.id, name: f.name, file: f.file, type: f.type, group: f.group })));
    }

    // === API: 读取文件 ===
    const m1 = p.match(/^\/api\/file\/(\w+)$/);
    if (m1 && req.method === 'GET') {
      const f = FILES.find(x => x.id === m1[1]);
      if (!f) return json(res, { error: '文件不存在' }, 404);
      try {
        const content = fs.readFileSync(f.path, 'utf-8');
        console.log(`[读取] ${f.file} (${content.length} 字符)`);
        return json(res, { id: f.id, content, filePath: f.path });
      } catch (e) {
        console.error(`[读取失败] ${f.file}: ${e.message}`);
        return json(res, { error: '读取失败: ' + e.message }, 500);
      }
    }

    // === API: 保存文件 ===
    if (m1 && req.method === 'PUT') {
      const f = FILES.find(x => x.id === m1[1]);
      if (!f) return json(res, { error: '文件不存在' }, 404);
      try {
        const body = await readBody(req);
        // JSON 文件验证
        if (f.type === 'json') {
          try { JSON.parse(body.content); }
          catch (e) { return json(res, { error: 'JSON格式错误: ' + e.message }, 400); }
        }
        fs.writeFileSync(f.path, body.content, 'utf-8');
        console.log(`[保存] ${f.file}`);
        return json(res, { ok: true });
      } catch (e) {
        console.error(`[保存失败] ${f.file}: ${e.message}`);
        return json(res, { error: '保存失败: ' + e.message }, 500);
      }
    }

    // === API: 服务控制 ===
    if (p === '/api/service/napcat/start' && req.method === 'POST') return json(res, await startService('napcat'));
    if (p === '/api/service/napcat/stop' && req.method === 'POST') return json(res, stopService('napcat'));
    if (p === '/api/service/gateway/start' && req.method === 'POST') return json(res, await startService('gateway'));
    if (p === '/api/service/gateway/stop' && req.method === 'POST') return json(res, stopService('gateway'));

    // === API: 服务状态 ===
    if (p === '/api/status') {
      return json(res, {
        napcat: services.napcat.status,
        gateway: services.gateway.status,
      });
    }

    // === API: NapCat WebUI URL ===
    if (p === '/api/napcat-webui' && req.method === 'GET') {
      try {
        const webui = JSON.parse(fs.readFileSync(NAPCAT_WEBUI_CONFIG, 'utf-8'));
        const port = webui.port || 6099;
        const token = webui.token || '';
        const url = `http://127.0.0.1:${port}/webui${token ? '?token=' + token : ''}`;
        return json(res, { url, port, token });
      } catch (e) {
        return json(res, { error: e.message }, 500);
      }
    }

    // === API: 日志 ===
    const m2 = p.match(/^\/api\/logs\/(\w+)$/);
    if (m2) {
      const svc = services[m2[1]];
      if (!svc) return json(res, { error: '未知服务' }, 404);
      const since = parseInt(parsed.query.since || '0', 10);
      return json(res, { logs: svc.logs.slice(since), total: svc.logs.length });
    }

    // === API: 读取模型配置 ===
    if (p === '/api/models' && req.method === 'GET') {
      try {
        const config = JSON.parse(fs.readFileSync(CONFIG_PATH, 'utf-8'));
        const providers = {};
        for (const [name, prov] of Object.entries(config.models?.providers || {})) {
          const key = prov.apiKey || '';
          const masked = key.length > 8 ? key.slice(0, 4) + '****' + key.slice(-4) : key ? '****' : '';
          providers[name] = {
            baseUrl: prov.baseUrl || '',
            apiKey: masked,
            api: prov.api || '',
            models: (prov.models || []).map(m => ({ id: m.id, name: m.name || m.id, input: m.input || ['text'] })),
          };
        }
        return json(res, {
          providers,
          primaryModel: config.agents?.defaults?.model?.primary || '',
          primaryImageModel: config.agents?.defaults?.imageModel?.primary || '',
          imageModelFallbacks: config.agents?.defaults?.imageModel?.fallbacks || [],
        });
      } catch (e) {
        return json(res, { error: e.message }, 500);
      }
    }

    // === API: 保存模型配置 ===
    if (p === '/api/models' && req.method === 'PUT') {
      try {
        const config = JSON.parse(fs.readFileSync(CONFIG_PATH, 'utf-8'));
        const body = await readBody(req);
        if (body.primaryModel !== undefined) {
          config.agents.defaults.model.primary = body.primaryModel;
        }
        if (body.primaryImageModel !== undefined) {
          config.agents.defaults.imageModel.primary = body.primaryImageModel;
        }
        if (body.providerName && body.provider) {
          const prov = config.models.providers[body.providerName];
          if (prov) {
            if (body.provider.baseUrl !== undefined) prov.baseUrl = body.provider.baseUrl;
            // 跳过掩码后的 API Key（包含 **** 说明用户没有修改）
            if (body.provider.apiKey !== undefined && !body.provider.apiKey.includes('****')) {
              prov.apiKey = body.provider.apiKey;
            }
          }
        }
        fs.writeFileSync(CONFIG_PATH, JSON.stringify(config, null, 2), 'utf-8');
        console.log('[模型配置] 已保存');
        return json(res, { ok: true });
      } catch (e) {
        return json(res, { error: e.message }, 500);
      }
    }

    // === API: 测试API连接 ===
    if (p === '/api/test-connection' && req.method === 'POST') {
      const body = await readBody(req);
      const { baseUrl, apiKey, modelId } = body;
      if (!baseUrl || !apiKey || !modelId) return json(res, { ok: false, message: '缺少参数' });

      try {
        const endpoint = baseUrl.replace(/\/$/, '') + '/chat/completions';
        const parsed = new URL(endpoint);
        const postData = JSON.stringify({
          model: modelId,
          messages: [{ role: 'user', content: 'hi' }],
          max_tokens: 1,
        });
        const mod = parsed.protocol === 'https:' ? https : http;
        const result = await new Promise((resolve) => {
          const req2 = mod.request({
            hostname: parsed.hostname,
            port: parsed.port || (parsed.protocol === 'https:' ? 443 : 80),
            path: parsed.pathname,
            method: 'POST',
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer ' + apiKey,
              'Content-Length': Buffer.byteLength(postData),
            },
          }, (resp) => {
            let body2 = '';
            resp.on('data', c => body2 += c);
            resp.on('end', () => {
              if (resp.statusCode >= 200 && resp.statusCode < 300) {
                resolve({ ok: true, message: '连接成功 (HTTP ' + resp.statusCode + ')' });
              } else {
                let errMsg = 'HTTP ' + resp.statusCode;
                try { const d = JSON.parse(body2); errMsg = d.error?.message || errMsg; } catch(e) {}
                resolve({ ok: false, message: errMsg });
              }
            });
          });
          req2.on('error', e => resolve({ ok: false, message: e.message }));
          req2.setTimeout(15000, () => { req2.destroy(); resolve({ ok: false, message: '连接超时 (15s)' }); });
          req2.write(postData);
          req2.end();
        });
        return json(res, result);
      } catch (e) {
        return json(res, { ok: false, message: e.message });
      }
    }

    // === API: 获取工具状态 ===
    if (p === '/api/tools' && req.method === 'GET') {
      try {
        const config = JSON.parse(fs.readFileSync(CONFIG_PATH, 'utf-8'));
        const deny = (config.tools && config.tools.deny) || [];
        const catalog = TOOL_CATALOG.map(item => ({
          ...item,
          enabled: !deny.includes(item.id),
        }));
        return json(res, { deny, catalog });
      } catch (e) {
        return json(res, { error: e.message }, 500);
      }
    }

    // === API: 更新工具状态 ===
    if (p === '/api/tools' && req.method === 'PUT') {
      try {
        const config = JSON.parse(fs.readFileSync(CONFIG_PATH, 'utf-8'));
        const body = await readBody(req);
        let deny = Array.isArray(body.deny) ? body.deny : [];
        // 安全：不允许禁用必需工具
        deny = deny.filter(id => {
          const item = TOOL_CATALOG.find(t => t.id === id);
          return item && item.type !== 'essential';
        });
        if (!config.tools) config.tools = {};
        config.tools.deny = deny;
        fs.writeFileSync(CONFIG_PATH, JSON.stringify(config, null, 2), 'utf-8');
        console.log('[工具管理] deny列表已更新:', deny);
        return json(res, { ok: true, deny });
      } catch (e) {
        return json(res, { error: e.message }, 500);
      }
    }

    // === API: 表情包列表 ===
    if (p === '/api/stickers' && req.method === 'GET') {
      try {
        const data = JSON.parse(fs.readFileSync(STICKERS_JSON, 'utf-8'));
        return json(res, data);
      } catch (e) {
        return json(res, { error: e.message }, 500);
      }
    }

    // === API: 表情包图片 ===
    const mStickerImg = p.match(/^\/api\/stickers\/image\/([a-f0-9]+\.\w+)$/);
    if (mStickerImg && req.method === 'GET') {
      const filePath = path.join(STICKERS_DIR, mStickerImg[1]);
      if (!fs.existsSync(filePath)) { res.writeHead(404); return res.end('Not Found'); }
      const ext = path.extname(filePath).toLowerCase();
      const mime = { '.jpg': 'image/jpeg', '.jpeg': 'image/jpeg', '.png': 'image/png', '.gif': 'image/gif', '.webp': 'image/webp' }[ext] || 'application/octet-stream';
      res.writeHead(200, { 'Content-Type': mime, 'Cache-Control': 'public, max-age=86400' });
      return fs.createReadStream(filePath).pipe(res);
    }

    // === API: 上传表情包 ===
    if (p === '/api/stickers' && req.method === 'POST') {
      try {
        const body = await readBody(req);
        const { name, description, usage, category, frequency, imageData } = body;
        if (!name || !imageData) return json(res, { error: '缺少名称或图片数据' }, 400);

        const data = JSON.parse(fs.readFileSync(STICKERS_JSON, 'utf-8'));
        if (data[name]) return json(res, { error: `表情包"${name}"已存在` }, 400);

        // 解码 base64 图片
        let base64 = imageData;
        let ext = '.jpg';
        const dataUrlMatch = imageData.match(/^data:image\/(\w+);base64,(.+)$/);
        if (dataUrlMatch) {
          ext = '.' + dataUrlMatch[1].replace('jpeg', 'jpg');
          base64 = dataUrlMatch[2];
        }
        const buf = Buffer.from(base64, 'base64');
        if (buf.length > 5 * 1024 * 1024) return json(res, { error: '图片大小超过5MB限制' }, 400);

        const hash = crypto.createHash('md5').update(buf).digest('hex');
        const filename = hash + ext;
        fs.writeFileSync(path.join(STICKERS_DIR, filename), buf);

        data[name] = {
          file: filename,
          description: description || '',
          usage: usage || '',
          category: category || '其他',
          frequency: frequency || 'low',
        };
        fs.writeFileSync(STICKERS_JSON, JSON.stringify(data, null, 2), 'utf-8');
        console.log(`[表情包] 添加: ${name} -> ${filename}`);
        return json(res, { ok: true, filename });
      } catch (e) {
        return json(res, { error: e.message }, 500);
      }
    }

    // === API: 更新表情包元数据 ===
    const mStickerName = p.match(/^\/api\/stickers\/(.+)$/);
    if (mStickerName && req.method === 'PUT') {
      try {
        const stickerName = decodeURIComponent(mStickerName[1]);
        const data = JSON.parse(fs.readFileSync(STICKERS_JSON, 'utf-8'));
        if (!data[stickerName]) return json(res, { error: `表情包"${stickerName}"不存在` }, 404);

        const body = await readBody(req);
        const entry = data[stickerName];
        if (body.description !== undefined) entry.description = body.description;
        if (body.usage !== undefined) entry.usage = body.usage;
        if (body.category !== undefined) entry.category = body.category;
        if (body.frequency !== undefined) entry.frequency = body.frequency;

        // 重命名
        if (body.newName && body.newName !== stickerName) {
          if (data[body.newName]) return json(res, { error: `名称"${body.newName}"已被占用` }, 400);
          data[body.newName] = entry;
          delete data[stickerName];
        }

        fs.writeFileSync(STICKERS_JSON, JSON.stringify(data, null, 2), 'utf-8');
        console.log(`[表情包] 更新: ${stickerName}`);
        return json(res, { ok: true });
      } catch (e) {
        return json(res, { error: e.message }, 500);
      }
    }

    // === API: 删除表情包 ===
    if (mStickerName && req.method === 'DELETE') {
      try {
        const stickerName = decodeURIComponent(mStickerName[1]);
        const data = JSON.parse(fs.readFileSync(STICKERS_JSON, 'utf-8'));
        if (!data[stickerName]) return json(res, { error: `表情包"${stickerName}"不存在` }, 404);

        const entry = data[stickerName];
        const file = typeof entry === 'string' ? entry : entry.file;
        // 删除图片文件
        const filePath = path.join(STICKERS_DIR, file);
        if (fs.existsSync(filePath)) fs.unlinkSync(filePath);

        delete data[stickerName];
        fs.writeFileSync(STICKERS_JSON, JSON.stringify(data, null, 2), 'utf-8');
        console.log(`[表情包] 删除: ${stickerName}`);
        return json(res, { ok: true });
      } catch (e) {
        return json(res, { error: e.message }, 500);
      }
    }

    // === API: 同步表情包到 AGENTS.md ===
    if (p === '/api/stickers/sync-agents' && req.method === 'POST') {
      try {
        const data = JSON.parse(fs.readFileSync(STICKERS_JSON, 'utf-8'));

        // 按分类分组
        const categories = ['困惑/疑问类', '无语/嫌弃类', '开心/得意类', '难过/委屈类', '愤怒/暴躁类', '搞怪/玩梗类', '可爱/撒娇类', '围观/吃瓜类', '其他'];
        const grouped = {};
        for (const cat of categories) grouped[cat] = [];

        for (const [name, entry] of Object.entries(data)) {
          const e = typeof entry === 'string' ? { file: entry, description: '', usage: '', category: '其他', frequency: 'low' } : entry;
          const cat = categories.includes(e.category) ? e.category : '其他';
          grouped[cat].push({ name, ...e });
        }

        // 频率分组
        const high = [], medium = [], low = [];
        for (const [name, entry] of Object.entries(data)) {
          const e = typeof entry === 'string' ? { frequency: 'low' } : entry;
          if (e.frequency === 'high') high.push(name);
          else if (e.frequency === 'medium') medium.push(name);
          else low.push(name);
        }

        // 生成 markdown
        let md = '';
        md += '在消息中插入 [sticker:名称] 即可发送收藏的表情包图片，系统会自动转成图片发出去。\n\n';
        md += '发表情包的唯一方式是 [sticker:名称]，例如 [sticker:花花]。\n';
        md += '绝对不能用CQ:image、base64、图片URL或任何其他方式发图片。\n\n';
        md += '如果对方问"有没有表情包"、"发个可爱的表情包"之类的话，发2-3个你喜欢的就行（每个用单独一条消息），不要把所有表情包都列出来。\n\n';
        md += '### 可用表情包\n\n';

        for (const cat of categories) {
          const items = grouped[cat];
          if (items.length === 0) continue;
          md += `**${cat}**\n`;
          md += '| 名称 | 描述 | 什么时候用 |\n';
          md += '|------|------|------------|\n';
          for (const item of items) {
            md += `| ${item.name} | ${item.description || ''} | ${item.usage || ''} |\n`;
          }
          md += '\n';
        }

        md += '### 使用习惯\n\n';
        md += '**你有自己常用的表情包。** 就像真人一样，不是每个表情包用的频率都一样。你最喜欢用可爱类的：\n\n';
        if (high.length > 0) md += `**高频常用（你的最爱，经常随手就发）：**\n- ${high.join('、')}\n\n`;
        if (medium.length > 0) md += `**中频（合适的时候会用）：**\n- ${medium.join('、')}\n\n`;
        md += '**低频（特定场景才用）：**\n- 其他所有表情包，需要场景特别贴合才会想起来用\n\n';

        md += '### 使用规则\n';
        md += '- 表情包单独用一条message发，不要和文字混在一起\n';
        md += '- **不要每句话都发表情包**，大概每5-8轮对话用一个就行\n';
        md += '- 心情好的时候更爱发，心情不好的时候基本不发\n';
        md += '- 大部分时候用你常用的那几个，偶尔换换口味\n';
        md += '- 如果不确定用哪个，不用就行，别硬凑\n';
        md += '- 不要连续两次用同一个表情包';

        // 替换 AGENTS.md 中标记之间的内容
        let agentsMd = fs.readFileSync(AGENTS_MD_PATH, 'utf-8');
        const startTag = '<!-- STICKERS_START -->';
        const endTag = '<!-- STICKERS_END -->';
        const startIdx = agentsMd.indexOf(startTag);
        const endIdx = agentsMd.indexOf(endTag);

        if (startIdx === -1 || endIdx === -1) {
          // 标记不存在，自动追加到文件末尾
          agentsMd = agentsMd.trimEnd() + '\n\n' + startTag + '\n' + md + '\n' + endTag + '\n';
        } else {
          agentsMd = agentsMd.substring(0, startIdx + startTag.length) + '\n' + md + '\n' + agentsMd.substring(endIdx);
        }
        fs.writeFileSync(AGENTS_MD_PATH, agentsMd, 'utf-8');
        console.log('[表情包] 已同步到 AGENTS.md');
        return json(res, { ok: true });
      } catch (e) {
        return json(res, { error: e.message }, 500);
      }
    }

    res.writeHead(404);
    res.end('Not Found');
  } catch (e) {
    console.error('[服务器错误]', e);
    if (!res.headersSent) {
      res.writeHead(500, { 'Content-Type': 'application/json; charset=utf-8' });
      res.end(JSON.stringify({ error: '服务器内部错误: ' + e.message }));
    }
  }
});

server.listen(PORT, HOST, () => {
  const addr = `http://${HOST}:${PORT}`;
  console.log(`\n  海棠管理面板已启动: ${addr}\n`);
  // 自动打开浏览器
  const { exec } = require('child_process');
  exec(`start ${addr}`);
});

// 优雅退出：关闭子进程
process.on('SIGINT', () => {
  for (const name of Object.keys(services)) {
    if (services[name].proc) {
      try { spawn('taskkill', ['/pid', String(services[name].proc.pid), '/f', '/t'], { stdio: 'ignore' }); } catch (e) {}
    }
  }
  process.exit(0);
});
