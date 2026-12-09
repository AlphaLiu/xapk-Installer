'use strict';
/**
 * 极简 ZIP 读取器（只读）。
 * 用途：在不动用外部解压工具的前提下，列出 XAPK 内容并读取单个条目
 * （AndroidManifest.xml / manifest.json / icon.png）。
 */
const fs = require('fs');
const zlib = require('zlib');

const EOCD_SIG = 0x06054b50;
const EOCD64_SIG = 0x06064b50;
const EOCD64_LOC_SIG = 0x07064b50;
const CD_SIG = 0x02014b50;
const LOCAL_SIG = 0x04034b50;

function fail(msg) {
  const err = new Error(msg);
  err.code = 'EZIP';
  throw err;
}

function readAt(fd, pos, len) {
  const buf = Buffer.alloc(len);
  let off = 0;
  while (off < len) {
    const n = fs.readSync(fd, buf, off, len - off, pos + off);
    if (n <= 0) break;
    off += n;
  }
  return off === len ? buf : buf.subarray(0, off);
}

function findEocd(fd, size) {
  const tailLen = Math.min(size, 66 * 1024);
  const tail = readAt(fd, size - tailLen, tailLen);
  for (let i = tail.length - 22; i >= 0; i--) {
    if (tail.readUInt32LE(i) === EOCD_SIG) {
      const commentLen = tail.readUInt16LE(i + 20);
      if (i + 22 + commentLen <= tail.length) return size - tailLen + i;
    }
  }
  fail('不是有效的 ZIP 容器（找不到目录结尾）。文件可能已损坏或被截断。');
}

function entryName(buf, flags) {
  const raw = buf.toString(flags & 0x800 ? 'utf8' : 'latin1');
  return raw.replace(/\\/g, '/');
}

/**
 * @returns {{path:string, compression:number, compressedSize:number, size:number, crc:number, localOffset:number, isDir:boolean}[]}
 */
function listEntries(filePath) {
  const fd = fs.openSync(filePath, 'r');
  try {
    const size = fs.fstatSync(fd).size;
    if (size < 22) fail('文件太小，不像 ZIP/XAPK。');
    const eocdPos = findEocd(fd, size);
    const eocd = readAt(fd, eocdPos, 22);

    let total = eocd.readUInt16LE(10);
    let cdSize = eocd.readUInt32LE(12);
    let cdOffset = eocd.readUInt32LE(16);

    if (total === 0xffff || cdSize === 0xffffffff || cdOffset === 0xffffffff) {
      const loc = readAt(fd, eocdPos - 20, 20);
      if (loc.readUInt32LE(0) === EOCD64_LOC_SIG) {
        const e64Pos = Number(loc.readBigUInt64LE(8));
        const e64 = readAt(fd, e64Pos, 56);
        if (e64.readUInt32LE(0) === EOCD64_SIG) {
          total = Number(e64.readBigUInt64LE(32));
          cdSize = Number(e64.readBigUInt64LE(40));
          cdOffset = Number(e64.readBigUInt64LE(48));
        }
      }
    }

    const cd = readAt(fd, cdOffset, cdSize);
    const entries = [];
    let p = 0;
    for (let i = 0; i < total && p + 46 <= cd.length; i++) {
      if (cd.readUInt32LE(p) !== CD_SIG) break;
      const flags = cd.readUInt16LE(p + 8);
      const compression = cd.readUInt16LE(p + 10);
      const crc = cd.readUInt32LE(p + 16);
      let compressedSize = cd.readUInt32LE(p + 20);
      let uncompressedSize = cd.readUInt32LE(p + 24);
      const nameLen = cd.readUInt16LE(p + 28);
      const extraLen = cd.readUInt16LE(p + 30);
      const commentLen = cd.readUInt16LE(p + 32);
      let localOffset = cd.readUInt32LE(p + 42);
      const name = entryName(cd.subarray(p + 46, p + 46 + nameLen), flags);

      // ZIP64 extra field
      if (uncompressedSize === 0xffffffff || compressedSize === 0xffffffff || localOffset === 0xffffffff) {
        let q = p + 46 + nameLen;
        const extraEnd = q + extraLen;
        while (q + 4 <= extraEnd) {
          const id = cd.readUInt16LE(q);
          const len = cd.readUInt16LE(q + 2);
          if (id === 0x0001) {
            let r = q + 4;
            if (uncompressedSize === 0xffffffff && r + 8 <= q + 4 + len) { uncompressedSize = Number(cd.readBigUInt64LE(r)); r += 8; }
            if (compressedSize === 0xffffffff && r + 8 <= q + 4 + len) { compressedSize = Number(cd.readBigUInt64LE(r)); r += 8; }
            if (localOffset === 0xffffffff && r + 8 <= q + 4 + len) { localOffset = Number(cd.readBigUInt64LE(r)); r += 8; }
            break;
          }
          q += 4 + len;
        }
      }

      entries.push({
        path: name,
        compression,
        compressedSize,
        size: uncompressedSize,
        crc,
        localOffset,
        isDir: name.endsWith('/'),
      });
      p += 46 + nameLen + extraLen + commentLen;
    }
    return entries;
  } finally {
    fs.closeSync(fd);
  }
}

function readEntry(filePath, entry, { maxSize = 32 * 1024 * 1024 } = {}) {
  if (!entry || entry.isDir) return Buffer.alloc(0);
  if (entry.size > maxSize) fail(`条目 ${entry.path} 过大（${entry.size} 字节），已跳过。`);
  const fd = fs.openSync(filePath, 'r');
  try {
    const lh = readAt(fd, entry.localOffset, 30);
    if (lh.readUInt32LE(0) !== LOCAL_SIG) fail(`条目 ${entry.path} 的本地头损坏。`);
    const nameLen = lh.readUInt16LE(26);
    const extraLen = lh.readUInt16LE(28);
    const dataPos = entry.localOffset + 30 + nameLen + extraLen;
    const raw = readAt(fd, dataPos, entry.compressedSize);
    if (entry.compression === 0) return raw;
    if (entry.compression === 8) {
      try {
        return zlib.inflateRawSync(raw, { maxOutputLength: Math.max(entry.size + 1024, 1024) });
      } catch (e) {
        fail(`解压 ${entry.path} 失败：${e.message}`);
      }
    }
    fail(`不支持 ${entry.path} 的压缩方式（${entry.compression}）。`);
  } finally {
    fs.closeSync(fd);
  }
}

function extractAll(filePath, outDir, entries) {
  const path = require('path');
  for (const entry of entries) {
    if (entry.isDir) continue;
    const target = path.join(outDir, entry.path);
    const resolved = path.resolve(target);
    if (!resolved.startsWith(path.resolve(outDir) + path.sep)) {
      fail(`拒绝解压可疑路径：${entry.path}`);
    }
    fs.mkdirSync(path.dirname(resolved), { recursive: true });
    fs.writeFileSync(resolved, readEntry(filePath, entry, { maxSize: Number.MAX_SAFE_INTEGER }));
  }
}

module.exports = { listEntries, readEntry, extractAll };
