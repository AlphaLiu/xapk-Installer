'use strict';
const fs = require('fs');
const path = require('path');
const https = require('https');
const { spawn } = require('child_process');

const APP_ROOT = path.join(__dirname, '..', '..');
const TOOLS_DIR = path.join(APP_ROOT, 'tools');

const TOOLS = [
  {
    id: 'apkeditor',
    file: 'APKEditor.jar',
    label: 'APKEditor',
    urls: [
      'https://github.com/REAndroid/APKEditor/releases/download/V1.4.3/APKEditor-1.4.3.jar',
      'https://gh-proxy.com/https://github.com/REAndroid/APKEditor/releases/download/V1.4.3/APKEditor-1.4.3.jar',
    ],
  },
  {
    id: 'signer',
    file: 'uber-apk-signer.jar',
    label: 'uber-apk-signer',
    urls: [
      'https://github.com/patrickfav/uber-apk-signer/releases/download/v1.3.0/uber-apk-signer-1.3.0.jar',
      'https://gh-proxy.com/https://github.com/patrickfav/uber-apk-signer/releases/download/v1.3.0/uber-apk-signer-1.3.0.jar',
    ],
  },
];

function toolPath(id) {
  const t = TOOLS.find((x) => x.id === id);
  return t ? path.join(TOOLS_DIR, t.file) : null;
}

function download(url, dest, onProgress, redirects = 0) {
  return new Promise((resolve, reject) => {
    if (redirects > 6) return reject(new Error('重定向次数过多'));
    const req = https.get(
      url,
      { headers: { 'User-Agent': 'xapk2apk/1.0' }, timeout: 30000 },
      (res) => {
        if (res.statusCode >= 300 && res.statusCode < 400 && res.headers.location) {
          res.resume();
          return resolve(download(new URL(res.headers.location, url).toString(), dest, onProgress, redirects + 1));
        }
        if (res.statusCode !== 200) {
          res.resume();
          return reject(new Error(`HTTP ${res.statusCode}`));
        }
        const total = Number(res.headers['content-length'] || 0);
        let received = 0;
        const out = fs.createWriteStream(dest);
        res.on('data', (chunk) => {
          received += chunk.length;
          if (onProgress) onProgress(received, total);
        });
        res.pipe(out);
        out.on('finish', () => out.close(() => resolve({ bytes: received })));
        out.on('error', reject);
        res.on('error', reject);
      }
    );
    req.on('timeout', () => req.destroy(new Error('连接超时')));
    req.on('error', reject);
  });
}

async function ensureTools(onLog) {
  fs.mkdirSync(TOOLS_DIR, { recursive: true });
  const missing = TOOLS.filter((t) => !fs.existsSync(path.join(TOOLS_DIR, t.file)));
  for (const tool of missing) {
    const dest = path.join(TOOLS_DIR, tool.file);
    const tmp = `${dest}.part`;
    let lastErr = null;
    for (const url of tool.urls) {
      try {
        onLog && onLog(`下载 ${tool.label}（${url.includes('gh-proxy') ? '镜像' : 'GitHub'}）…`);
        await download(url, tmp, (received, total) => {
          if (onLog && total > 0) {
            const pct = Math.round((received / total) * 100);
            if (pct % 20 === 0) onLog(`  ${tool.label} ${pct}% (${(received / 1048576).toFixed(1)} MB)`);
          }
        });
        fs.renameSync(tmp, dest);
        lastErr = null;
        break;
      } catch (e) {
        lastErr = e;
        try { fs.unlinkSync(tmp); } catch {}
      }
    }
    if (lastErr) {
      throw new Error(`无法下载 ${tool.label}：${lastErr.message}。可手动把 ${tool.file} 放进 tools 目录。`);
    }
  }
  return TOOLS.map((t) => ({ ...t, path: path.join(TOOLS_DIR, t.file), ok: fs.existsSync(path.join(TOOLS_DIR, t.file)) }));
}

function javaVersion() {
  return new Promise((resolve) => {
    let out = '';
    let child;
    try {
      child = spawn('java', ['-version'], { windowsHide: true });
    } catch (e) {
      return resolve({ ok: false, error: e.message });
    }
    child.stdout.on('data', (d) => (out += d.toString('utf8')));
    child.stderr.on('data', (d) => (out += d.toString('utf8')));
    child.on('error', (e) => resolve({ ok: false, error: e.message }));
    child.on('close', (code) => {
      const m = out.match(/version "([^"]+)"/) || out.match(/(\d+\.\d+[\w.\-]*)/);
      if (code === 0) resolve({ ok: true, version: m ? m[1] : out.trim().split(/\r?\n/)[0] });
      else resolve({ ok: false, error: out.trim() || `退出码 ${code}` });
    });
  });
}

function javaVersionSync() {
  try {
    const out = require('child_process').execFileSync('java', ['-version'], {
      windowsHide: true,
      stdio: ['ignore', 'pipe', 'pipe'],
      timeout: 15000,
    });
    return String(out);
  } catch (e) {
    return String(e.stderr || e.message || '');
  }
}

function status() {
  const tools = TOOLS.map((t) => ({
    id: t.id,
    label: t.label,
    file: t.file,
    path: path.join(TOOLS_DIR, t.file),
    ok: fs.existsSync(path.join(TOOLS_DIR, t.file)),
    size: fs.existsSync(path.join(TOOLS_DIR, t.file)) ? fs.statSync(path.join(TOOLS_DIR, t.file)).size : 0,
  }));
  const vt = javaVersionSync();
  const m = vt.match(/version "([^"]+)"/) || vt.match(/(\d+\.\d+[\w.\-]*)/);
  return {
    tools,
    toolsReady: tools.every((t) => t.ok),
    java: { ok: !/error|not found|不是内部或外部命令/i.test(vt) && !!m, version: m ? m[1] : null, raw: vt.trim() },
  };
}

module.exports = { TOOLS_DIR, ensureTools, toolPath, javaVersion, status, statusSync: status };
