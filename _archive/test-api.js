const https = require('https');
const fs = require('fs');
const path = require('path');

const clawdDev = path.join(__dirname, 'clawd-dev');
const soul = fs.readFileSync(path.join(clawdDev, 'SOUL.md'), 'utf-8');
const user = fs.readFileSync(path.join(clawdDev, 'USER.md'), 'utf-8');
const identity = fs.readFileSync(path.join(clawdDev, 'IDENTITY.md'), 'utf-8');
const agents = fs.readFileSync(path.join(clawdDev, 'AGENTS.md'), 'utf-8');

const systemPrompt = soul + '\n\n' + identity + '\n\n' + user + '\n\n' + agents;

console.log('System prompt length:', systemPrompt.length, 'chars');

const body = JSON.stringify({
  model: 'claude-sonnet-4-5-20250929',
  messages: [
    { role: 'system', content: systemPrompt },
    { role: 'user', content: 'Read HEARTBEAT.md if it exists. If nothing needs attention, reply HEARTBEAT_OK.' }
  ],
  max_tokens: 50
});

const req = https.request({
  hostname: 'runanytime.hxi.me',
  path: '/v1/chat/completions',
  method: 'POST',
  headers: {
    'Content-Type': 'application/json',
    'Authorization': 'Bearer sk-KY6wguSGyRH0VkoI90m8zAk5BndCH6Z2LWKhMuUMqg32h9P6'
  }
}, res => {
  let d = '';
  res.on('data', c => d += c);
  res.on('end', () => {
    console.log('HTTP', res.statusCode);
    console.log(d.substring(0, 800));
  });
});

req.write(body);
req.end();
