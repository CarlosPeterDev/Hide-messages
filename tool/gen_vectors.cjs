// Generates golden test vectors from the ORIGINAL web implementation's logic
// (the code that used to live in index.html) so the Flutter port can be
// checked for byte-for-byte compatibility.
//
//   npm i lz-string && node tool/gen_vectors.cjs > test/vectors.json
//
const LZString = require('lz-string');
const { webcrypto } = require('node:crypto');
const crypto = webcrypto;

const ZW0 = '\u200B', ZW1 = '\u200C', ZWD = '\u200D', ZWS = '\uFEFF';
const FLAG_COMPRESSED = 0x01, FLAG_ENCRYPTED = 0x02;

async function deriveKey(password, salt) {
  const enc = new TextEncoder();
  const raw = await crypto.subtle.importKey('raw', enc.encode(password), 'PBKDF2', false, ['deriveKey']);
  return crypto.subtle.deriveKey(
    { name: 'PBKDF2', salt, iterations: 100000, hash: 'SHA-256' },
    raw, { name: 'AES-GCM', length: 256 }, false, ['encrypt', 'decrypt']);
}
async function aesEncrypt(text, password) {
  const enc = new TextEncoder();
  const salt = crypto.getRandomValues(new Uint8Array(16));
  const iv = crypto.getRandomValues(new Uint8Array(12));
  const key = await deriveKey(password, salt);
  const ct = await crypto.subtle.encrypt({ name: 'AES-GCM', iv }, key, enc.encode(text));
  const out = new Uint8Array(16 + 12 + ct.byteLength);
  out.set(salt, 0); out.set(iv, 16); out.set(new Uint8Array(ct), 28);
  return out;
}
function bytesToZW(bytes) {
  let zw = ZWS;
  for (let i = 0; i < bytes.length; i++) {
    const b = bytes[i];
    for (let bit = 7; bit >= 0; bit--) zw += (b >> bit) & 1 ? ZW1 : ZW0;
    if (i < bytes.length - 1) zw += ZWD;
  }
  return zw;
}
function injectZW(visible, zwPayload, scatter) {
  if (!visible) return zwPayload;
  if (!scatter) return visible[0] + zwPayload + visible.slice(1);
  const zwChars = [...zwPayload];
  const visChars = [...visible];
  const N = visChars.length, P = zwChars.length;
  let result = '', zwIdx = 0;
  for (let i = 0; i < N; i++) {
    const target = Math.round((i / N) * P);
    while (zwIdx < target && zwIdx < P) result += zwChars[zwIdx++];
    result += visChars[i];
  }
  while (zwIdx < P) result += zwChars[zwIdx++];
  return result;
}
async function encodeMessage(visible, hidden, password, useCompress, useScatter) {
  let flags = 0, text = hidden;
  if (useCompress) { text = LZString.compressToUTF16(text); flags |= FLAG_COMPRESSED; }
  let dataBytes;
  if (password) { dataBytes = await aesEncrypt(text, password); flags |= FLAG_ENCRYPTED; }
  else dataBytes = new TextEncoder().encode(text);
  const payload = new Uint8Array(1 + dataBytes.length);
  payload[0] = flags; payload.set(dataBytes, 1);
  return injectZW(visible, bytesToZW(payload), useScatter);
}

const esc = (s) => s.replace(/[\u007f-\uffff]/g, (c) => '\\u' + c.charCodeAt(0).toString(16).padStart(4, '0'));

(async () => {
  const long = 'The quick brown fox jumps over the lazy dog. '.repeat(6) + 'مرحبا بالعالم 🌟 你好，世界';
  const cases = [
    { name: 'plain', visible: 'Hello world', hidden: 'secret', password: '', compress: false, scatter: false },
    { name: 'plain-scatter', visible: 'Hello world, this is ordinary text', hidden: 'meet at 9', password: '', compress: false, scatter: true },
    { name: 'compress', visible: 'Nothing to see here', hidden: long, password: '', compress: true, scatter: false },
    { name: 'compress-scatter', visible: 'Lorem ipsum dolor sit amet 😀 consectetur', hidden: long, password: '', compress: true, scatter: true },
    { name: 'unicode-hidden', visible: 'Hi', hidden: 'سر 🔑 密码', password: '', compress: false, scatter: false },
    { name: 'empty-visible', visible: '', hidden: 'only hidden', password: '', compress: false, scatter: false },
    { name: 'aes', visible: 'Totally normal message', hidden: 'top secret payload', password: 'pässword🔑', compress: false, scatter: false },
    { name: 'aes-compress-scatter', visible: 'Totally normal message, honest', hidden: long, password: 'hunter2', compress: true, scatter: true },
  ];
  for (const c of cases) {
    c.encoded = esc(await encodeMessage(c.visible, c.hidden, c.password, c.compress, c.scatter));
    c.deterministic = !c.password;
    c.visible = esc(c.visible); c.hidden = esc(c.hidden); c.password = esc(c.password);
  }
  const lzInputs = ['', 'a', 'hello hello hello hello', long, 'سر 🔑 密码', 'abcabcabcabcabcabc'.repeat(20)];
  const lz = lzInputs.map((s) => ({ input: esc(s), utf16: esc(LZString.compressToUTF16(s)) }));
  process.stdout.write(JSON.stringify({ cases, lz }, null, 1).replace(/\\\\u/g, '\\u'));
})();
