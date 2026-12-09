'use strict';
const path = require('path');
const { listEntries, readEntry } = require('./zip');
const { parseManifest } = require('./axml');

const ABIS = [
  'arm64-v8a', 'armeabi-v7a', 'armeabi', 'x86_64', 'x86', 'mips', 'mips64', 'riscv64',
];
const DENSITIES = ['ldpi', 'mdpi', 'tvdpi', 'hdpi', 'xhdpi', 'xxhdpi', 'xxxhdpi', 'anydpi', 'nodpi'];

function humanSize(bytes) {
  if (!Number.isFinite(bytes) || bytes <= 0) return '0 B';
  const units = ['B', 'KB', 'MB', 'GB', 'TB'];
  const i = Math.min(Math.floor(Math.log(bytes) / Math.log(1024)), units.length - 1);
  const value = bytes / 1024 ** i;
  return `${value >= 100 || i === 0 ? Math.round(value) : value.toFixed(1)} ${units[i]}`;
}

function classifySplit(splitName, fileName) {
  const raw = String(splitName || '').trim();
  const id = raw.replace(/^config\./i, '').toLowerCase();
  const fromFile = path.basename(fileName, '.apk').replace(/^config\./i, '').toLowerCase();
  const key = id || fromFile;

  if (ABIS.includes(key)) return { type: 'abi', label: key, title: `原生库 ${key}` };
  if (DENSITIES.includes(key)) return { type: 'density', label: key, title: `屏幕密度 ${key}` };
  if (key && (ABIS.includes(fromFile) || DENSITIES.includes(fromFile))) {
    const k = ABIS.includes(fromFile) ? fromFile : fromFile;
    return {
      type: ABIS.includes(k) ? 'abi' : 'density',
      label: k,
      title: `${ABIS.includes(k) ? '原生库' : '屏幕密度'} ${k}`,
    };
  }
  if (/^[a-z]{2,3}([_-][a-z0-9]{2,4})?$/i.test(key)) {
    return { type: 'locale', label: key, title: `语言资源 ${key}` };
  }
  return { type: 'feature', label: raw || fromFile || 'split', title: `功能拆分 ${raw || fromFile}` };
}

function pickIcon(entries, manifestJson) {
  const candidates = [];
  if (manifestJson && typeof manifestJson.icon === 'string') candidates.push(manifestJson.icon);
  candidates.push('icon.png', 'Icon.png', 'icon.jpg', 'icon.webp');
  const byName = new Map(entries.map((e) => [e.path.toLowerCase(), e]));
  for (const c of candidates) {
    const e = byName.get(String(c).toLowerCase().replace(/^\/+/, ''));
    if (e && e.size > 0 && e.size < 4 * 1024 * 1024) return e;
  }
  return null;
}

/**
 * 解析 XAPK：识别基础 APK、拆分 APK、OBB 与图标。
 */
function inspectXapk(filePath) {
  const entries = listEntries(filePath);
  const apkEntries = entries.filter(
    (e) => !e.isDir && /\.apk$/i.test(e.path) && !e.path.startsWith('META-INF/')
  );
  if (!apkEntries.length) {
    const err = new Error('这个 XAPK 里没有找到任何 .apk 文件。');
    err.code = 'EXAPK';
    throw err;
  }

  let manifestJson = null;
  const mjEntry = entries.find((e) => !e.isDir && /(^|\/)manifest\.json$/i.test(e.path));
  if (mjEntry && mjEntry.size < 2 * 1024 * 1024) {
    try {
      manifestJson = JSON.parse(readEntry(filePath, mjEntry).toString('utf8'));
    } catch {
      manifestJson = null;
    }
  }

  const apks = apkEntries.map((entry) => {
    let meta = { ok: false };
    try {
      const manifestEntry = entries.find(
        (e) => !e.isDir && e.path === `${path.posix.dirname(entry.path)}/AndroidManifest.xml`.replace(/^\.\//, '')
      ) || null;
      // 压缩包内 APK 是嵌套文件，需要单独打开才能读它的清单
      const tmp = require('os').tmpdir();
      const fs = require('fs');
      const dir = fs.mkdtempSync(path.join(tmp, 'xapk-mf-'));
      const tmpApk = path.join(dir, 'a.apk');
      fs.writeFileSync(tmpApk, readEntry(filePath, entry, { maxSize: Number.MAX_SAFE_INTEGER }));
      meta = inspectApkFile(tmpApk);
      fs.rmSync(dir, { recursive: true, force: true });
      void manifestEntry;
    } catch (e) {
      meta = { ok: false, error: e.message };
    }
    return { entry, meta };
  });

  const base =
    apks.find((a) => a.meta.ok && !a.meta.split) ||
    apks.find((a) => /(^|\/)base\.apk$/i.test(a.entry.path)) ||
    apks.reduce((a, b) => (a.entry.size >= b.entry.size ? a : b));

  const splits = apks
    .filter((a) => a !== base)
    .map((a) => {
      const split = a.meta.split || '';
      return {
        path: a.entry.path,
        size: a.entry.size,
        split,
        ...classifySplit(split, a.entry.path),
      };
    })
    .sort((x, y) => x.type.localeCompare(y.type) || x.label.localeCompare(y.label));

  const obbs = entries
    .filter((e) => !e.isDir && /(^|\/)Android\/obb\//i.test(e.path))
    .map((e) => ({ path: e.path, size: e.size }));

  const iconEntry = pickIcon(entries, manifestJson);
  let icon = null;
  if (iconEntry) {
    try {
      const buf = readEntry(filePath, iconEntry, { maxSize: 4 * 1024 * 1024 });
      const ext = path.extname(iconEntry.path).toLowerCase();
      const mime = ext === '.webp' ? 'image/webp' : ext === '.jpg' || ext === '.jpeg' ? 'image/jpeg' : 'image/png';
      icon = `data:${mime};base64,${buf.toString('base64')}`;
    } catch {
      icon = null;
    }
  }

  const baseMeta = base.meta.ok ? base.meta : {};
  const displayName =
    (manifestJson && (manifestJson.name || manifestJson.label)) ||
    baseMeta.label && !String(baseMeta.label).startsWith('@') && baseMeta.label ||
    path.basename(filePath, path.extname(filePath));

  return {
    file: filePath,
    fileName: path.basename(filePath),
    fileSize: require('fs').statSync(filePath).size,
    displayName: String(displayName).trim() || path.basename(filePath, path.extname(filePath)),
    packageName: (manifestJson && manifestJson.package_name) || baseMeta.package || null,
    versionName: (manifestJson && manifestJson.version_name) || baseMeta.versionName || null,
    versionCode: (manifestJson && manifestJson.version_code) || baseMeta.versionCode || null,
    minSdk: (manifestJson && manifestJson.min_sdk_version) || baseMeta.minSdk || null,
    targetSdk: (manifestJson && manifestJson.target_sdk_version) || baseMeta.targetSdk || null,
    icon,
    baseApk: { path: base.entry.path, size: base.entry.size },
    splits,
    obbs,
    apkCount: apks.length,
    totalApkSize: apks.reduce((sum, a) => sum + a.entry.size, 0),
    hasApkEditorManifest: !!manifestJson,
  };
}

function inspectApkFile(apkPath) {
  const entries = listEntries(apkPath);
  const manifestEntry = entries.find((e) => !e.isDir && e.path === 'AndroidManifest.xml');
  if (!manifestEntry) return { ok: false, error: 'APK 内没有 AndroidManifest.xml' };
  const meta = parseManifest(readEntry(apkPath, manifestEntry));
  return { ...meta, size: require('fs').statSync(apkPath).size };
}

module.exports = { inspectXapk, inspectApkFile, humanSize, classifySplit };
