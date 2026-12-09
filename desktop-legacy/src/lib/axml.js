'use strict';
/**
 * 精简的二进制 AndroidManifest.xml（AXML）读取器。
 * 只取出界面需要的信息：包名、版本、split 名称。不解析资源表。
 */

const RES_ATTR = {
  0x01010001: 'label',
  0x0101021b: 'versionCode',
  0x0101021c: 'versionName',
  0x01010270: 'versionCodeMajor',
  0x01010576: 'compileSdkVersion',
  0x01010577: 'compileSdkVersionCodename',
};

function parseStringPool(buf, offset) {
  const headerSize = buf.readUInt16LE(offset + 2);
  const stringCount = buf.readUInt32LE(offset + 8);
  const flags = buf.readUInt32LE(offset + 16);
  const stringsStart = buf.readUInt32LE(offset + 20);
  const isUtf8 = (flags & 0x100) !== 0;
  const offsetsPos = offset + headerSize;
  const strings = new Array(stringCount);

  for (let i = 0; i < stringCount; i++) {
    const strOffset = offset + stringsStart + buf.readUInt32LE(offsetsPos + i * 4);
    try {
      if (isUtf8) {
        // u16 length (UTF-16 units), then u8 byte length (varint), then bytes
        let p = strOffset + 2;
        let blen = buf.readUInt8(p++);
        if (blen & 0x80) blen = ((blen & 0x7f) << 8) | buf.readUInt8(p++);
        strings[i] = buf.subarray(p, p + blen).toString('utf8');
      } else {
        const len = buf.readUInt16LE(strOffset);
        strings[i] = buf.subarray(strOffset + 2, strOffset + 2 + len * 2).toString('utf16le');
      }
    } catch {
      strings[i] = '';
    }
  }
  return strings;
}

function readAttributes(buf, pos, count, stringPool, resMap) {
  const attrs = {};
  for (let i = 0; i < count; i++) {
    const p = pos + i * 20;
    if (p + 20 > buf.length) break;
    const nameIdx = buf.readInt32LE(p + 4);
    const rawIdx = buf.readInt32LE(p + 8);
    const dataType = buf.readUInt8(p + 15);
    const data = buf.readUInt32LE(p + 16);

    let name = nameIdx >= 0 ? stringPool[nameIdx] : undefined;
    if (name === undefined && resMap) {
      // 少数编译器只在资源映射里保留属性 id
      const resId = dataType === 0x01 ? data : undefined;
      if (resId && RES_ATTR[resId]) name = RES_ATTR[resId];
    }
    if (!name) continue;

    let value;
    if (dataType === 0x03) value = rawIdx >= 0 ? stringPool[rawIdx] : stringPool[data];
    else if (dataType === 0x10) value = data | 0;
    else if (dataType === 0x11) value = '0x' + data.toString(16);
    else if (dataType === 0x12) value = data !== 0;
    else if (dataType === 0x01) value = `@0x${data.toString(16)}`;
    else if (dataType === 0x02) value = '?0x' + data.toString(16);
    else value = data;

    // 同名属性优先保留首个（manifest 元素上不会重复）
    if (attrs[name] === undefined) attrs[name] = value;
  }
  return attrs;
}

/** @returns {{ok:boolean, error?:string, package?:string, split?:string, versionCode?:number, versionName?:string, elements?:number}} */
function parseManifest(buffer) {
  const buf = Buffer.isBuffer(buffer) ? buffer : Buffer.from(buffer);
  if (buf.length < 8) return { ok: false, error: 'AndroidManifest.xml 为空' };
  const fileType = buf.readUInt16LE(0);
  if (fileType !== 0x0003) {
    return { ok: false, error: '不是二进制 AXML（可能是纯文本清单）' };
  }

  let stringPool = [];
  let resMap = null;
  let pos = 8;
  let found = null;

  while (pos + 8 <= buf.length) {
    const type = buf.readUInt16LE(pos);
    const headerSize = buf.readUInt16LE(pos + 2);
    const size = buf.readUInt32LE(pos + 4);
    if (size < 8 || pos + size > buf.length) break;

    if (type === 0x0001) {
      stringPool = parseStringPool(buf, pos);
    } else if (type === 0x0180) {
      resMap = [];
      const n = Math.floor((size - headerSize) / 4);
      for (let i = 0; i < n; i++) resMap.push(buf.readUInt32LE(pos + headerSize + i * 4));
    } else if (type === 0x0102) {
      // START_TAG
      const nameIdx = buf.readInt32LE(pos + 20);
      const attrStart = buf.readUInt16LE(pos + 24);
      const attrSize = buf.readUInt16LE(pos + 26);
      const attrCount = buf.readUInt16LE(pos + 28);
      const tag = stringPool[nameIdx] || '';

      if (tag === 'manifest' && !found) {
        const attrs = readAttributes(
          buf,
          pos + 16 + (attrStart || 20),
          attrCount,
          stringPool,
          resMap
        );
        found = {
          ok: true,
          package: typeof attrs.package === 'string' ? attrs.package : undefined,
          split: typeof attrs.split === 'string' ? attrs.split : undefined,
          versionCode: typeof attrs.versionCode === 'number' ? attrs.versionCode : undefined,
          versionName: typeof attrs.versionName === 'string' ? attrs.versionName : undefined,
          label: typeof attrs.label === 'string' ? attrs.label : undefined,
          minSdk: typeof attrs.minSdkVersion === 'number' ? attrs.minSdkVersion : undefined,
          targetSdk: typeof attrs.targetSdkVersion === 'number' ? attrs.targetSdkVersion : undefined,
        };
      }
    }
    pos += size;
  }

  return found || { ok: false, error: '清单里找不到 <manifest> 标签' };
}

module.exports = { parseManifest };
