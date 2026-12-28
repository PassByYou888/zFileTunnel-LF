/* zFileTunnel Web Console — dependency-free frontend */
(() => {
  'use strict';

  // ---------------------------------------------------------------------------
  // Small DOM helpers
  // ---------------------------------------------------------------------------
  const $ = (id) => document.getElementById(id);
  const tick = (ms = 0) => new Promise((r) => setTimeout(r, ms));

  function el(tag, cls, text) {
    const n = document.createElement(tag);
    if (cls) n.className = cls;
    if (text !== undefined && text !== null) n.textContent = text;
    return n;
  }

  const ICONS = {
    folder: '<svg viewBox="0 0 24 24"><path d="M3.5 7.5A2.5 2.5 0 0 1 6 5h3.2l1.8 2.2H18A2.5 2.5 0 0 1 20.5 9.7v7.8A2.5 2.5 0 0 1 18 20H6a2.5 2.5 0 0 1-2.5-2.5z"/></svg>',
    folderOpen: '<svg viewBox="0 0 24 24"><path d="M3.5 8A2.5 2.5 0 0 1 6 5.5h3l1.8 2H18a2.5 2.5 0 0 1 2.5 2.5v1H5.8a2 2 0 0 0-1.9 1.4L3.5 16z"/><path d="M4.2 18.5 6 12.4a2 2 0 0 1 1.9-1.4h11.9a1 1 0 0 1 .95 1.3l-1.4 4.8a2 2 0 0 1-1.9 1.4z"/></svg>',
    file: '<svg viewBox="0 0 24 24"><path d="M7 3.5h6.5L18.5 8v11A1.5 1.5 0 0 1 17 20.5H7A1.5 1.5 0 0 1 5.5 19V5A1.5 1.5 0 0 1 7 3.5z"/><path d="M13.5 3.5V8h5"/></svg>',
    download: '<svg viewBox="0 0 24 24"><path d="M12 4v11"/><path d="m7.5 11 4.5 4.5 4.5-4.5"/><path d="M5 19.5h14"/></svg>',
    upload: '<svg viewBox="0 0 24 24"><path d="M12 19.5V8.5"/><path d="m7.5 12 4.5-4.5 4.5 4.5"/><path d="M5 4.5h14"/></svg>',
    search: '<svg viewBox="0 0 24 24"><circle cx="11" cy="11" r="6.5"/><path d="m16 16 4 4"/></svg>',
    folderPlus: '<svg viewBox="0 0 24 24"><path d="M3.5 7.5A2.5 2.5 0 0 1 6 5h3.2l1.8 2.2H18a2.5 2.5 0 0 1 2.5 2.5v7.8A2.5 2.5 0 0 1 18 20H6a2.5 2.5 0 0 1-2.5-2.5z"/><path d="M12 10.5v6M9 13.5h6"/></svg>',
    refresh: '<svg viewBox="0 0 24 24"><path d="M19.5 12a7.5 7.5 0 1 1-2.2-5.3"/><path d="M19.5 4.5v4.2h-4.2"/></svg>',
    info: '<svg viewBox="0 0 24 24"><circle cx="12" cy="12" r="8.5"/><path d="M12 11v5.5"/><circle cx="12" cy="7.8" r=".9" fill="currentColor" stroke="none"/></svg>',
    trash: '<svg viewBox="0 0 24 24"><path d="M4.5 7h15"/><path d="M9 7V4.8h6V7"/><path d="M6.5 7l.8 12.2A1.5 1.5 0 0 0 8.8 20.5h6.4a1.5 1.5 0 0 0 1.5-1.3L17.5 7"/><path d="M10 11v5.5M14 11v5.5"/></svg>',
    edit: '<svg viewBox="0 0 24 24"><path d="m5 16.5-.7 3.2 3.2-.7L18.8 7.7a2.1 2.1 0 0 0-3-3z"/><path d="m14.2 6.5 3 3"/></svg>',
    hash: '<svg viewBox="0 0 24 24"><path d="M9.5 4 7.8 20M15.8 4l-1.7 16M5 9h14.5M4.5 15H19"/></svg>',
    shield: '<svg viewBox="0 0 24 24"><path d="M12 3.5 19 6v5.4c0 4.4-2.7 7.4-7 9.1-4.3-1.7-7-4.7-7-9.1V6z"/><path d="m9.2 12 2 2 3.6-3.8"/></svg>',
    monitor: '<svg viewBox="0 0 24 24"><rect x="3.5" y="4.5" width="17" height="11.5" rx="2"/><path d="M9 20h6M12 16v4"/></svg>',
    sun: '<svg viewBox="0 0 24 24"><circle cx="12" cy="12" r="4"/><path d="M12 2.8v2M12 19.2v2M2.8 12h2M19.2 12h2M5.5 5.5l1.4 1.4M17.1 17.1l1.4 1.4M18.5 5.5l-1.4 1.4M6.9 17.1l-1.4 1.4"/></svg>',
    moon: '<svg viewBox="0 0 24 24"><path d="M20 14.2A8.2 8.2 0 0 1 9.8 4a8.4 8.4 0 1 0 10.2 10.2z"/></svg>',
    windows: '<svg viewBox="0 0 24 24"><path d="M4 6.2 10.5 5v6.1H4zM12 4.8 20 3.5v7.6h-8zM4 12.9h6.5V19L4 17.8zM12 12.9h8v7.6L12 19.2z"/></svg>',
    linux: '<svg viewBox="0 0 24 24"><path d="M12 3.5c-2.4 0-3.8 1.9-3.8 4.5 0 1.5-.5 2.5-1.4 3.8-1 1.3-1.6 2.5-1.6 4.2 0 2.1 1.5 3.5 3.3 3.5.8 0 1.4-.3 2-.7.5.3 1 .3 1.5.3s1-.1 1.5-.3c.6.4 1.2.7 2 .7 1.8 0 3.3-1.4 3.3-3.5 0-1.7-.6-2.9-1.6-4.2-.9-1.3-1.4-2.3-1.4-3.8 0-2.6-1.4-4.5-3.8-4.5z"/><path d="M10 8.5c.4.3 1 .3 2 0M14 8.5c-.4.3-1 .3-2 0"/></svg>',
    apple: '<svg viewBox="0 0 24 24"><path d="M15.8 12.7c0-2.2 1.8-3.2 1.9-3.3-1-1.5-2.6-1.7-3.2-1.7-1.4-.1-2.7.8-3.4.8-.7 0-1.8-.8-3-.8-1.5 0-3 .9-3.8 2.3-1.6 2.8-.4 7 1.2 9.3.8 1.1 1.7 2.3 2.9 2.3 1.2 0 1.6-.8 3-.8s1.8.8 3 .8 2.1-1.1 2.9-2.2c.9-1.3 1.3-2.6 1.3-2.7-.1 0-2.8-1.1-2.8-4z"/><path d="M13.7 6.2c.7-.8 1.1-1.9 1-3-1 0-2.2.6-2.9 1.5-.6.7-1.2 1.9-1 3 1 .1 2.2-.6 2.9-1.5z"/></svg>',
    generic: '<svg viewBox="0 0 24 24"><path d="M15 3.5H7A1.5 1.5 0 0 0 5.5 5v14A1.5 1.5 0 0 0 7 20.5h10a1.5 1.5 0 0 0 1.5-1.5V7z"/><path d="M15 3.5V7h3.5"/><path d="M9 12h6M9 15.5h6"/></svg>'
  };

  function initIcons(root = document) {
    root.querySelectorAll('[data-icon]').forEach((n) => {
      n.innerHTML = ICONS[n.dataset.icon] || '';
    });
  }

  function icon(name, cls = '') {
    const span = el('span', cls);
    span.innerHTML = ICONS[name] || '';
    return span;
  }

  // ---------------------------------------------------------------------------
  // SHA-256 / HMAC-SHA256 / PBKDF2-HMAC-SHA256 (pure JS, works without WebCrypto)
  // ---------------------------------------------------------------------------
  const K256 = new Uint32Array([
    0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
    0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
    0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
    0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
    0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
    0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
    0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
    0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2
  ]);
  const IV256 = new Uint32Array([
    0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a, 0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19
  ]);
  const rotr = (x, n) => (x >>> n) | (x << (32 - n));

  function sha256Compress(state, bytes, offset) {
    const w = new Uint32Array(64);
    for (let i = 0; i < 16; i++) {
      const p = offset + i * 4;
      w[i] = ((bytes[p] << 24) | (bytes[p + 1] << 16) | (bytes[p + 2] << 8) | bytes[p + 3]) >>> 0;
    }
    for (let i = 16; i < 64; i++) {
      const s0 = (rotr(w[i - 15], 7) ^ rotr(w[i - 15], 18) ^ (w[i - 15] >>> 3)) >>> 0;
      const s1 = (rotr(w[i - 2], 17) ^ rotr(w[i - 2], 19) ^ (w[i - 2] >>> 10)) >>> 0;
      w[i] = (w[i - 16] + s0 + w[i - 7] + s1) >>> 0;
    }
    let a = state[0], b = state[1], c = state[2], d = state[3];
    let e = state[4], f = state[5], g = state[6], h = state[7];
    for (let i = 0; i < 64; i++) {
      const S1 = (rotr(e, 6) ^ rotr(e, 11) ^ rotr(e, 25)) >>> 0;
      const ch = ((e & f) ^ (~e & g)) >>> 0;
      const temp1 = (h + S1 + ch + K256[i] + w[i]) >>> 0;
      const S0 = (rotr(a, 2) ^ rotr(a, 13) ^ rotr(a, 22)) >>> 0;
      const maj = ((a & b) ^ (a & c) ^ (b & c)) >>> 0;
      const temp2 = (S0 + maj) >>> 0;
      h = g; g = f; f = e; e = (d + temp1) >>> 0;
      d = c; c = b; b = a; a = (temp1 + temp2) >>> 0;
    }
    state[0] = (state[0] + a) >>> 0; state[1] = (state[1] + b) >>> 0;
    state[2] = (state[2] + c) >>> 0; state[3] = (state[3] + d) >>> 0;
    state[4] = (state[4] + e) >>> 0; state[5] = (state[5] + f) >>> 0;
    state[6] = (state[6] + g) >>> 0; state[7] = (state[7] + h) >>> 0;
  }

  function writeLength(bytes, pos, totalBytes) {
    const bits = totalBytes * 8;
    const hi = Math.floor(bits / 4294967296) >>> 0;
    const lo = bits >>> 0;
    bytes[pos] = (hi >>> 24) & 255; bytes[pos + 1] = (hi >>> 16) & 255;
    bytes[pos + 2] = (hi >>> 8) & 255; bytes[pos + 3] = hi & 255;
    bytes[pos + 4] = (lo >>> 24) & 255; bytes[pos + 5] = (lo >>> 16) & 255;
    bytes[pos + 6] = (lo >>> 8) & 255; bytes[pos + 7] = lo & 255;
  }

  function stateToBytes(state) {
    const out = new Uint8Array(32);
    for (let i = 0; i < 8; i++) {
      out[i * 4] = (state[i] >>> 24) & 255; out[i * 4 + 1] = (state[i] >>> 16) & 255;
      out[i * 4 + 2] = (state[i] >>> 8) & 255; out[i * 4 + 3] = state[i] & 255;
    }
    return out;
  }

  function sha256Bytes(data) {
    const state = IV256.slice();
    let off = 0;
    while (off + 64 <= data.length) {
      sha256Compress(state, data, off);
      off += 64;
    }
    const rem = data.length - off;
    const pad = rem < 56 ? (56 - rem) : (120 - rem);
    const tail = new Uint8Array(rem + pad + 8);
    tail.set(data.subarray(off), 0);
    tail[rem] = 0x80;
    writeLength(tail, tail.length - 8, data.length);
    for (let p = 0; p < tail.length; p += 64) sha256Compress(state, tail, p);
    return stateToBytes(state);
  }

  class Sha256 {
    constructor() {
      this.state = IV256.slice();
      this.buf = new Uint8Array(64);
      this.bufLen = 0;
      this.total = 0;
    }
    update(data) {
      this.total += data.length;
      let off = 0;
      if (this.bufLen > 0) {
        const take = Math.min(64 - this.bufLen, data.length);
        this.buf.set(data.subarray(0, take), this.bufLen);
        this.bufLen += take;
        off = take;
        if (this.bufLen === 64) {
          sha256Compress(this.state, this.buf, 0);
          this.bufLen = 0;
        }
      }
      while (off + 64 <= data.length) {
        sha256Compress(this.state, data, off);
        off += 64;
      }
      if (off < data.length) {
        this.buf.set(data.subarray(off), 0);
        this.bufLen = data.length - off;
      }
      return this;
    }
    digest() {
      const state = this.state.slice();
      const rem = this.bufLen;
      const pad = rem < 56 ? (56 - rem) : (120 - rem);
      const tail = new Uint8Array(rem + pad + 8);
      tail.set(this.buf.subarray(0, rem), 0);
      tail[rem] = 0x80;
      writeLength(tail, tail.length - 8, this.total);
      for (let p = 0; p < tail.length; p += 64) sha256Compress(state, tail, p);
      return stateToBytes(state);
    }
  }

  function bytesToHex(bytes) {
    let out = '';
    for (let i = 0; i < bytes.length; i++) out += bytes[i].toString(16).padStart(2, '0');
    return out;
  }
  function hexToBytes(hex) {
    const out = new Uint8Array(hex.length / 2);
    for (let i = 0; i < out.length; i++) out[i] = parseInt(hex.substr(i * 2, 2), 16);
    return out;
  }
  function utf8(s) { return new TextEncoder().encode(s); }

  function hmacSha256(key, msg) {
    let k = key;
    if (k.length > 64) k = sha256Bytes(k);
    const ipad = new Uint8Array(64 + msg.length);
    const opad = new Uint8Array(64 + 32);
    for (let i = 0; i < 64; i++) {
      const b = i < k.length ? k[i] : 0;
      ipad[i] = b ^ 0x36;
      opad[i] = b ^ 0x5c;
    }
    ipad.set(msg, 64);
    const inner = sha256Bytes(ipad);
    opad.set(inner, 64);
    return sha256Bytes(opad);
  }

  function pbkdf2Sha256(passwordBytes, saltBytes, iterations) {
    const block = new Uint8Array(saltBytes.length + 4);
    block.set(saltBytes, 0);
    block[block.length - 4] = 0; block[block.length - 3] = 0;
    block[block.length - 2] = 0; block[block.length - 1] = 1;
    let u = hmacSha256(passwordBytes, block);
    const t = u.slice();
    for (let i = 1; i < iterations; i++) {
      u = hmacSha256(passwordBytes, u);
      for (let j = 0; j < 32; j++) t[j] ^= u[j];
    }
    return t;
  }

  // ---------------------------------------------------------------------------
  // Formatting helpers
  // ---------------------------------------------------------------------------
  function formatBytes(n) {
    n = Number(n) || 0;
    if (n < 1024) return `${n} B`;
    const units = ['KiB', 'MiB', 'GiB', 'TiB'];
    let v = n;
    let i = -1;
    do { v /= 1024; i++; } while (v >= 1024 && i < units.length - 1);
    return `${v >= 100 ? v.toFixed(0) : v.toFixed(1)} ${units[i]}`;
  }
  function formatTime(unix) {
    if (!unix) return '—';
    try {
      return new Date(Number(unix) * 1000).toLocaleString('zh-CN', { hour12: false });
    } catch (_) { return '—'; }
  }
  function joinPath(dir, name) {
    const d = (dir || '').replace(/^\/+|\/+$/g, '');
    const n = (name || '').replace(/^\/+/, '');
    return d ? `${d}/${n}` : n;
  }
  function baseName(p) {
    const parts = (p || '').split('/').filter(Boolean);
    return parts.length ? parts[parts.length - 1] : '';
  }
  function copyText(text) {
    if (navigator.clipboard && navigator.clipboard.writeText) {
      return navigator.clipboard.writeText(text).catch(() => fallbackCopy(text));
    }
    return Promise.resolve(fallbackCopy(text));
  }
  function fallbackCopy(text) {
    const ta = el('textarea');
    ta.value = text;
    ta.style.position = 'fixed';
    ta.style.opacity = '0';
    document.body.appendChild(ta);
    ta.select();
    try { document.execCommand('copy'); } catch (_) {}
    ta.remove();
  }

  // ---------------------------------------------------------------------------
  // App state
  // ---------------------------------------------------------------------------
  const state = {
    user: '',
    label: '',
    app: 'zFileTunnel',
    readonly: false,
    chunkSize: 1048576,
    version: '',
    path: '',
    entries: [],
    filter: '',
    sessionExpiresAt: 0,
    stats: { calls: 0, auths: 0, bytesUp: 0, bytesDown: 0 },
    stateTimer: null,
    sessionTimer: null
  };

  // ---------------------------------------------------------------------------
  // Theme
  // ---------------------------------------------------------------------------
  function currentTheme() {
    return document.documentElement.getAttribute('data-theme') === 'dark' ? 'dark' : 'light';
  }
  function applyTheme(theme) {
    document.documentElement.setAttribute('data-theme', theme);
    const nextIcon = theme === 'dark' ? 'sun' : 'moon';
    const t1 = $('themeLoginBtn');
    const t2 = $('themeAppBtn');
    if (t1) t1.innerHTML = ICONS[nextIcon];
    if (t2) {
      const first = t2.querySelector('span');
      if (first) first.innerHTML = ICONS[nextIcon];
    }
  }
  function toggleTheme() {
    applyTheme(currentTheme() === 'dark' ? 'light' : 'dark');
  }
  function initTheme() {
    // v5.2 Flux Workbench: always start in the light theme; dark is an
    // explicit per-session toggle and never a persisted/system startup default.
    applyTheme('light');
  }

  // ---------------------------------------------------------------------------
  // API client
  // ---------------------------------------------------------------------------
  class ApiError extends Error {
    constructor(message, code, status) {
      super(message);
      this.code = code || '';
      this.status = status || 0;
    }
  }

  async function parseJsonResponse(res) {
    const ct = res.headers.get('content-type') || '';
    let data = null;
    if (ct.includes('application/json')) {
      try { data = await res.json(); } catch (_) { data = null; }
    }
    if (!data) {
      let text = '';
      try { text = await res.text(); } catch (_) {}
      if (!res.ok) throw new ApiError(text || `请求失败（HTTP ${res.status}）`, '', res.status);
      return { ok: true };
    }
    if (!res.ok || data.ok === false) {
      throw new ApiError(data.error || `请求失败（HTTP ${res.status}）`, data.code || '', res.status);
    }
    return data;
  }

  async function api(url, opts = {}) {
    const o = Object.assign({}, opts);
    o.headers = Object.assign({ 'X-ZFT-Web': '1' }, opts.headers || {});
    if (o.json !== undefined) {
      o.headers['Content-Type'] = 'application/json';
      o.body = JSON.stringify(o.json);
      delete o.json;
    }
    const noAuth = o.noAuthRedirect;
    delete o.noAuthRedirect;
    let res;
    try {
      res = await fetch(url, o);
    } catch (e) {
      throw new ApiError('无法连接服务器，请检查网络或服务状态', 'network', 0);
    }
    if (res.status === 401 && !noAuth) handleUnauthorized();
    let data;
    try {
      data = await parseJsonResponse(res);
    } catch (e) {
      if (res.status === 401 && !noAuth) handleUnauthorized();
      throw e;
    }
    return data;
  }

  // ---------------------------------------------------------------------------
  // Toast / transfer dock
  // ---------------------------------------------------------------------------
  function toast(message, kind = '') {
    const wrap = $('toastWrap');
    const node = el('div', `toast ${kind}`.trim(), message);
    wrap.appendChild(node);
    setTimeout(() => {
      node.style.opacity = '0';
      node.style.transform = 'translateY(-6px)';
      node.style.transition = 'all .2s ease';
      setTimeout(() => node.remove(), 220);
    }, 3200);
  }

  const transfers = [];
  let transferSeq = 0;
  function addTransfer(type, name) {
    const item = {
      id: `t${++transferSeq}`,
      type,
      name,
      status: type === 'upload' ? '等待上传' : '等待下载',
      pct: 0,
      state: 'running',
      cancelFn: null
    };
    transfers.push(item);
    $('transferDock').hidden = false;
    renderTransfers();
    return item;
  }
  function updateTransfer(item, patch) {
    Object.assign(item, patch);
    renderTransfers();
  }
  function removeTransfer(item) {
    const i = transfers.indexOf(item);
    if (i >= 0) transfers.splice(i, 1);
    if (!transfers.length) $('transferDock').hidden = true;
    renderTransfers();
  }
  function renderTransfers() {
    const list = $('transferList');
    list.textContent = '';
    transfers.forEach((item) => {
      const card = el('div', `dock-item ${item.state}`);
      const row = el('div', 'dock-row');
      const name = el('span', 'dock-name', item.name);
      name.title = item.name;
      const status = el('span', 'dock-status', item.status);
      row.appendChild(name);
      row.appendChild(status);
      if (item.state === 'running' && item.cancelFn) {
        const cancel = el('button', 'dock-cancel', '取消');
        cancel.type = 'button';
        cancel.addEventListener('click', () => item.cancelFn && item.cancelFn());
        row.appendChild(cancel);
      } else {
        const close = el('button', 'dock-cancel', '×');
        close.type = 'button';
        close.title = '移除任务';
        close.addEventListener('click', () => removeTransfer(item));
        row.appendChild(close);
      }
      const progress = el('div', `progress ${item.state === 'done' ? 'done' : item.state === 'error' ? 'error' : ''}`.trim());
      const bar = el('i');
      bar.style.width = `${Math.max(0, Math.min(100, item.pct))}%`;
      progress.appendChild(bar);
      card.appendChild(row);
      card.appendChild(progress);
      list.appendChild(card);
    });
  }

  // ---------------------------------------------------------------------------
  // Modal helpers
  // ---------------------------------------------------------------------------
  let modalCloser = null;

  function openModal(opts) {
    const backdrop = $('modalBackdrop');
    $('modalEyebrow').textContent = opts.eyebrow || '操作';
    $('modalTitle').textContent = opts.title || '';
    $('modalBox').classList.toggle('wide', !!opts.wide);
    const body = $('modalBody');
    body.textContent = '';
    if (Array.isArray(opts.body)) opts.body.forEach((n) => n && body.appendChild(n));
    else if (opts.body) body.appendChild(opts.body);
    const foot = $('modalFoot');
    foot.textContent = '';
    (opts.foot || []).forEach((b) => {
      const btn = el('button', b.className || 'btn btn-ghost', b.label);
      btn.type = 'button';
      btn.addEventListener('click', async () => {
        try {
          // Footer buttons without an explicit handler are passive close
          // buttons ("关闭", "知道了"). Calling b.onClick() unconditionally
          // threw "b.onClick is not a function" in the toast when clicked.
          if (typeof b.onClick === 'function') {
            const result = await b.onClick();
            if (result !== false && b.autoClose !== false) closeModal();
          } else if (b.autoClose !== false) {
            closeModal();
          }
        } catch (e) {
          toast(e.message || String(e), 'error');
        }
      });
      foot.appendChild(btn);
    });
    backdrop.hidden = false;
    const focusEl = opts.focus || body.querySelector('input,button,a');
    if (focusEl) setTimeout(() => { try { focusEl.focus(); } catch (_) {} }, 40);
  }

  function closeModal() {
    $('modalBackdrop').hidden = true;
    $('modalBody').textContent = '';
    $('modalFoot').textContent = '';
    if (modalCloser) {
      const f = modalCloser;
      modalCloser = null;
      f(null);
    }
  }

  function promptDialog({ eyebrow = '新建', title, label, value = '', confirmText = '确定', hint = '' }) {
    return new Promise((resolve) => {
      const wrap = el('div');
      wrap.style.display = 'grid';
      wrap.style.gap = '8px';
      wrap.appendChild(el('label', 'modal-label', label || '名称'));
      const input = el('input');
      input.type = 'text';
      input.value = value;
      input.maxLength = 180;
      input.autocomplete = 'off';
      input.spellcheck = false;
      if (!value) input.placeholder = '请输入名称';
      wrap.appendChild(input);
      const errorEl = el('p', 'form-error', '');
      errorEl.setAttribute('role', 'alert');
      errorEl.style.margin = '0';
      errorEl.style.display = 'none';
      wrap.appendChild(errorEl);
      const setInputError = (msg) => {
        errorEl.textContent = msg || '';
        errorEl.style.display = msg ? 'block' : 'none';
        input.setAttribute('aria-invalid', msg ? 'true' : 'false');
      };
      input.addEventListener('input', () => setInputError(''));
      if (hint) {
        const h = el('span', '', hint);
        h.style.fontSize = '12px';
        h.style.color = 'var(--muted)';
        wrap.appendChild(h);
      }
      const submit = () => {
        const v = input.value.trim();
        if (!v) {
          setInputError('名称不能为空，请输入有效名称。');
          input.focus();
          return false;
        }
        setInputError('');
        modalCloser = null;
        closeModal();
        resolve(v);
        return true;
      };
      input.addEventListener('keydown', (e) => {
        if (e.key === 'Enter') { e.preventDefault(); submit(); }
      });
      openModal({
        eyebrow, title, body: wrap, focus: input,
        foot: [
          { label: '取消', className: 'btn btn-ghost', onClick: () => { modalCloser = null; closeModal(); resolve(null); return false; } },
          { label: confirmText, className: 'btn btn-primary', onClick: submit }
        ]
      });
      modalCloser = (v) => resolve(v);
    });
  }

  function confirmDialog({ eyebrow = '请确认', title, message, confirmText = '确定', danger = false }) {
    return new Promise((resolve) => {
      const p = el('p', '', message);
      openModal({
        eyebrow, title, body: p,
        foot: [
          { label: '取消', className: 'btn btn-ghost', onClick: () => { modalCloser = null; closeModal(); resolve(false); return false; } },
          { label: confirmText, className: danger ? 'btn btn-danger' : 'btn btn-primary', onClick: () => { modalCloser = null; closeModal(); resolve(true); return false; } }
        ]
      });
      modalCloser = (v) => resolve(v === true);
    });
  }

  // ---------------------------------------------------------------------------
  // Clients & About modals
  // ---------------------------------------------------------------------------
  function platformOf(name) {
    const s = (name || '').toLowerCase();
    if (s.includes('windows') || s.includes('win64') || s.includes('win32') || s.includes('win-')) return 'windows';
    if (s.includes('linux') || s.includes('amd64') || s.includes('x86_64')) return 'linux';
    if (s.includes('macos') || s.includes('darwin') || s.includes('osx') || s.includes('apple')) return 'macos';
    return 'generic';
  }
  function platformLabel(p) {
    return p === 'windows' ? 'Windows' : p === 'linux' ? 'Linux' : p === 'macos' ? 'macOS' : '通用 / 其他';
  }

  async function showClientsModal() {
    const body = el('div');
    body.appendChild(el('p', '', '从当前服务器直接下载客户端包。管理员可将 Windows / Linux / macOS 的发布包放入服务端 clients 目录。'));
    const list = el('div', 'client-list');
    const loading = el('div', 'client-empty', '正在读取客户端列表…');
    list.appendChild(loading);
    body.appendChild(list);
    openModal({ eyebrow: '客户端', title: '下载桌面客户端', wide: true, body, foot: [{ label: '关闭', className: 'btn btn-ghost' }] });
    try {
      const data = await api('/api/clients', { noAuthRedirect: true });
      list.textContent = '';
      const clients = data.clients || [];
      if (!clients.length) {
        const empty = el('div', 'client-empty');
        empty.appendChild(el('strong', '', '服务器上暂未放置客户端包'));
        empty.appendChild(el('div', '', '把 Windows / Linux / macOS 客户端压缩包放进服务器启动目录下的 clients 文件夹后，这里会自动列出。'));
        list.appendChild(empty);
        return;
      }
      clients.forEach((c) => {
        const p = c.platform || platformOf(c.name);
        const row = el('div', 'client-row');
        const ico = el('div', 'client-ico');
        ico.innerHTML = ICONS[p] || ICONS.generic;
        const meta = el('div', 'client-meta');
        meta.appendChild(el('strong', '', c.name));
        meta.appendChild(el('small', '', `${platformLabel(p)} · ${formatBytes(c.size)} · ${formatTime(c.mtime)}`));
        const a = el('a', 'btn btn-soft', '下载');
        a.href = `/downloads/client/${encodeURIComponent(c.name)}`;
        a.setAttribute('download', c.name);
        row.appendChild(ico); row.appendChild(meta); row.appendChild(a);
        list.appendChild(row);
      });
    } catch (e) {
      list.textContent = '';
      list.appendChild(el('div', 'client-empty', `读取失败：${e.message}`));
    }
  }

  function showAboutModal() {
    const body = el('div', 'about-list');
    [
      ['LingoFuse 应用网格', '客户端通过 LingoFuse 发现并连接 zFileTunnel 服务；Web 端由同一服务进程内置的 HTTP 控制台提供，复用 LingoFuse 的认证与加密实现。'],
      ['挑战响应登录', '浏览器对共享口令执行 PBKDF2-HMAC-SHA256（20,000 次）派生认证密钥，再对服务端一次性 Nonce 计算 HMAC-SHA256 证明；口令明文不会发送到服务器。'],
      ['分块加密与完整性', '上传与下载分块使用 AES-256-CBC + HMAC-SHA256 封包，并绑定会话、传输 ID、序号、偏移、长度与路径；整文件另有 SHA-256 校验。'],
      ['路径沙箱', '所有操作限制在服务端 --root 目录内，拒绝绝对路径、..、Windows 保留名、ADS 冒号与符号链接/重解析点。'],
      ['传输层提示', 'Web 控制台本身监听 HTTP；公网部署请通过 HTTPS 反向代理（Caddy / Nginx）暴露，Web 会话 Cookie 设置为 HttpOnly + SameSite=Strict。']
    ].forEach(([title, desc]) => {
      const item = el('div', 'about-item');
      item.appendChild(el('strong', '', title));
      item.appendChild(el('span', '', desc));
      body.appendChild(item);
    });
    openModal({ eyebrow: '安全说明', title: '关于 zFileTunnel-LF', wide: true, body, foot: [{ label: '知道了', className: 'btn btn-primary' }] });
  }

  // ---------------------------------------------------------------------------
  // Login / session
  // ---------------------------------------------------------------------------
  async function loadPublicMeta() {
    try {
      const meta = await api('/api/meta', { noAuthRedirect: true });
      if (meta.label) {
        $('loginLabel').textContent = `${meta.label} · ${meta.readonly ? '只读' : '读写'}`;
        document.title = `${meta.label} · zFileTunnel Web`;
      }
      return meta;
    } catch (_) { return null; }
  }

  async function doLogin(e) {
    e.preventDefault();
    const errEl = $('loginError');
    errEl.textContent = '';
    const user = ($('loginUser').value || '').trim() || 'admin';
    const password = $('loginPassword').value;
    if (!password) { errEl.textContent = '请输入服务器共享口令'; return; }
    const btn = $('loginSubmit');
    btn.classList.add('loading');
    btn.disabled = true;
    btn.querySelector('.btn-label').textContent = '正在派生密钥…';
    try {
      await tick(30);
      const ch = await api('/api/auth/challenge', { noAuthRedirect: true });
      const iterations = Number(ch.iterations) || 20000;
      const saltText = `${ch.salt || 'zFileTunnel-LF/auth/v1|'}${String(ch.app || 'zFileTunnel').toLowerCase()}`;
      const authKey = pbkdf2Sha256(utf8(password), utf8(saltText), iterations);
      const proofMsg = utf8(`auth|${user}|${String(ch.nonce || '').toLowerCase()}`);
      const proof = bytesToHex(hmacSha256(authKey, proofMsg));
      btn.querySelector('.btn-label').textContent = '正在验证身份…';
      await tick(10);
      const session = await api('/api/auth/login', {
        method: 'POST', noAuthRedirect: true,
        json: { user, nonce: ch.nonce, proof }
      });
      $('loginPassword').value = '';
      showApp(session);
    } catch (err) {
      errEl.textContent = err.message || '登录失败';
    } finally {
      btn.classList.remove('loading');
      btn.disabled = false;
      btn.querySelector('.btn-label').textContent = '连接服务器';
    }
  }

  function handleUnauthorized() {
    if ($('appView').hidden) return;
    stopTimers();
    showLogin();
    toast('会话已失效，请重新登录', 'error');
  }

  function showLogin() {
    closeMobileSidebar();
    $('appView').hidden = true;
    $('loginView').hidden = false;
    $('loginError').textContent = '';
    loadPublicMeta();
    setTimeout(() => { try { $('loginPassword').focus(); } catch (_) {} }, 60);
  }

  function showApp(session) {
    state.user = session.user || 'admin';
    state.label = session.label || session.user || 'zFileTunnel';
    state.readonly = !!session.readonly;
    state.chunkSize = Number(session.chunkSize) || 1048576;
    state.version = session.version || '';
    state.sessionExpiresAt = Math.floor(Date.now() / 1000) + Number(session.expiresIn || 28800);
    state.path = '';
    state.entries = [];
    $('loginView').hidden = true;
    closeMobileSidebar();
    $('appView').hidden = false;
    $('userName').textContent = state.user;
    $('userAvatar').textContent = state.user.slice(0, 1).toUpperCase();
    $('sideServerLabel').textContent = state.label;
    $('sideApp').textContent = state.app || 'zFileTunnel';
    $('sideVersion').textContent = state.version ? `v${state.version}` : '';
    $('statChunk').textContent = `分块 ${formatBytes(state.chunkSize)}`;
    updateModeUI();
    document.title = `${state.label} · zFileTunnel Web`;
    startTimers();
    loadList();
    refreshState();
  }

  function updateModeUI() {
    $('statMode').textContent = state.readonly ? '只读' : '读写';
    $('statRootLabel').textContent = state.readonly ? '禁止写入操作' : '受控根目录';
    const sideMode = $('sideMode');
    sideMode.classList.toggle('readonly', state.readonly);
    sideMode.querySelector('span').textContent = state.readonly ? '只读模式' : '读写模式';
    $('statMode').style.color = state.readonly ? 'var(--warn)' : '';
    ['uploadBtn', 'newFolderBtn', 'emptyUploadBtn'].forEach((id) => {
      const b = $(id);
      if (b) { b.disabled = state.readonly; b.title = state.readonly ? '服务端处于只读模式' : ''; }
    });
  }

  function startTimers() {
    stopTimers();
    state.stateTimer = setInterval(() => { if (!$('appView').hidden) refreshState(true); }, 15000);
    state.sessionTimer = setInterval(updateSessionInfo, 30000);
    updateSessionInfo();
  }
  function stopTimers() {
    if (state.stateTimer) clearInterval(state.stateTimer);
    if (state.sessionTimer) clearInterval(state.sessionTimer);
    state.stateTimer = null;
    state.sessionTimer = null;
  }
  function updateSessionInfo() {
    const elx = $('sideSessionInfo');
    if (!state.sessionExpiresAt) { elx.textContent = '会话有效'; return; }
    const left = state.sessionExpiresAt - Math.floor(Date.now() / 1000);
    if (left <= 0) { elx.textContent = '会话已过期'; return; }
    const h = Math.floor(left / 3600);
    const m = Math.floor((left % 3600) / 60);
    elx.textContent = h > 0 ? `会话有效 · 剩余 ${h} 小时 ${m} 分` : `会话有效 · 剩余 ${m} 分`;
  }

  async function refreshState(silent = false) {
    try {
      const data = await api('/api/state', { noAuthRedirect: silent });
      state.label = data.label || state.label;
      state.readonly = !!data.readonly;
      state.chunkSize = Number(data.chunkSize) || state.chunkSize;
      state.version = data.version || state.version;
      state.stats = data.stats || state.stats;
      $('sideServerLabel').textContent = state.label;
      $('statUp').textContent = formatBytes(state.stats.bytesUp);
      $('statDown').textContent = formatBytes(state.stats.bytesDown);
      $('statCalls').textContent = Number(state.stats.calls || 0).toLocaleString('zh-CN');
      $('statChunk').textContent = `分块 ${formatBytes(state.chunkSize)}`;
      updateModeUI();
      $('connChip').classList.remove('offline');
      $('connChip').querySelector('span').textContent = '已连接';
    } catch (e) {
      if (!silent) {
        if (e.status !== 401) toast(e.message, 'error');
      } else {
        $('connChip').classList.add('offline');
        $('connChip').querySelector('span').textContent = '连接中断';
      }
    }
  }

  async function doLogout() {
    try { await api('/api/auth/logout', { method: 'POST', json: {}, noAuthRedirect: true }); } catch (_) {}
    stopTimers();
    state.path = ''; state.entries = []; state.filter = '';
    $('transferDock').hidden = true;
    transfers.length = 0;
    showLogin();
  }

  // ---------------------------------------------------------------------------
  // File list rendering
  // ---------------------------------------------------------------------------
  function renderBreadcrumbs() {
    const nav = $('breadcrumbs');
    nav.textContent = '';
    const segs = state.path ? state.path.split('/').filter(Boolean) : [];
    const root = el('button', 'crumb' + (segs.length ? '' : ' current'), '根目录');
    root.type = 'button';
    root.addEventListener('click', () => openDir(''));
    nav.appendChild(root);
    let acc = '';
    segs.forEach((seg, idx) => {
      nav.appendChild(el('span', 'crumb-sep', '/'));
      acc = acc ? `${acc}/${seg}` : seg;
      const b = el('button', 'crumb' + (idx === segs.length - 1 ? ' current' : ''), seg);
      b.type = 'button';
      b.title = seg;
      const target = acc;
      b.addEventListener('click', () => openDir(target));
      nav.appendChild(b);
    });
  }

  function visibleEntries() {
    const q = state.filter.trim().toLowerCase();
    if (!q) return state.entries;
    return state.entries.filter((e) => e.name.toLowerCase().includes(q));
  }

  function renderList() {
    const tbody = $('fileRows');
    tbody.textContent = '';
    const rows = visibleEntries();
    const table = document.querySelector('.file-table');
    const empty = $('emptyState');
    const hasRows = rows.length > 0;
    table.style.display = hasRows ? '' : 'none';
    empty.hidden = hasRows;
    if (!hasRows) {
      const filtered = state.entries.length > 0 && state.filter.trim() !== '';
      $('emptyTitle').textContent = filtered ? '没有匹配的项目' : '这个目录还是空的';
      $('emptyText').textContent = filtered ? '换个关键词试试，或清空筛选查看全部文件。' : '上传第一个文件，或新建一个文件夹开始整理。';
      $('emptyUploadBtn').hidden = filtered || state.readonly;
    }
    rows.forEach((entry) => {
      const tr = el('tr');
      const tdName = el('td', 'col-name');
      const nameCell = el('div', 'name-cell');
      const ico = el('div', 'file-icon' + (entry.isDir ? ' dir' : ''));
      ico.innerHTML = entry.isDir ? ICONS.folder : ICONS.file;
      const nameBtn = el('button', 'name-main');
      nameBtn.type = 'button';
      nameBtn.title = entry.name;
      const nameText = el('span', 'name-text', entry.name);
      const sub = el('span', 'name-sub', entry.isDir ? '文件夹' : '文件');
      nameBtn.appendChild(nameText);
      nameBtn.appendChild(sub);
      if (entry.isDir) nameBtn.addEventListener('click', () => openDir(joinPath(state.path, entry.name)));
      else nameBtn.addEventListener('click', () => showInfoModal(entry));
      if (!entry.isDir) {
        nameBtn.addEventListener('dblclick', () => downloadEntry(entry));
      }
      nameCell.appendChild(ico);
      nameCell.appendChild(nameBtn);
      tdName.appendChild(nameCell);
      tr.appendChild(tdName);

      const tdSize = el('td', 'muted-cell col-size', entry.isDir ? '—' : formatBytes(entry.size));
      tr.appendChild(tdSize);
      const tdTime = el('td', 'muted-cell col-time', formatTime(entry.mtime));
      tr.appendChild(tdTime);

      const tdActions = el('td', 'col-actions');
      const actions = el('div', 'row-actions');
      if (entry.isDir) {
        actions.appendChild(rowButton('folderOpen', '进入文件夹', () => openDir(joinPath(state.path, entry.name))));
      } else {
        actions.appendChild(rowButton('download', '下载', () => downloadEntry(entry)));
        actions.appendChild(rowButton('hash', '查看详情与 SHA-256', () => showInfoModal(entry)));
      }
      if (!state.readonly) {
        actions.appendChild(rowButton('edit', '重命名', () => renameEntry(entry)));
        actions.appendChild(rowButton('trash', '删除', () => deleteEntry(entry), true));
      }
      tdActions.appendChild(actions);
      tr.appendChild(tdActions);
      tbody.appendChild(tr);
    });

    const dirs = state.entries.filter((x) => x.isDir).length;
    const files = state.entries.length - dirs;
    $('listSummary').textContent = state.filter.trim()
      ? `筛选结果 ${rows.length} 个 / 共 ${state.entries.length} 个项目`
      : `${state.entries.length} 个项目 · ${dirs} 个文件夹 · ${files} 个文件`;
  }

  function rowButton(iconName, title, onClick, danger = false) {
    const b = el('button', 'row-btn' + (danger ? ' danger' : ''));
    b.type = 'button';
    b.title = title;
    b.setAttribute('aria-label', title);
    b.innerHTML = ICONS[iconName] || '';
    b.addEventListener('click', (e) => { e.stopPropagation(); onClick(); });
    return b;
  }

  async function loadList() {
    $('listLoading').hidden = false;
    try {
      const data = await api(`/api/list?path=${encodeURIComponent(state.path)}`);
      state.path = data.path || '';
      state.entries = data.entries || [];
      state.filter = '';
      $('searchInput').value = '';
      renderBreadcrumbs();
      renderList();
    } catch (e) {
      if (e.status !== 401) {
        toast(e.message || '读取目录失败', 'error');
        if (e.code === 'not_found' && state.path) {
          state.path = '';
          await loadList();
          return;
        }
      }
    } finally {
      $('listLoading').hidden = true;
    }
  }

  async function openDir(path) {
    state.path = (path || '').replace(/^\/+|\/+$/g, '');
    closeMobileSidebar();
    await loadList();
  }

  // ---------------------------------------------------------------------------
  // File actions: mkdir / rename / delete / info / upload / download
  // ---------------------------------------------------------------------------
  async function newFolder() {
    const name = await promptDialog({
      eyebrow: '新建', title: '新建文件夹', label: '文件夹名称',
      value: '', confirmText: '创建', hint: '将在当前目录下创建，支持中文与空格。'
    });
    if (!name) return;
    if (name.includes('/') || name.includes('\\')) { toast('文件夹名称不能包含斜杠', 'error'); return; }
    try {
      const target = joinPath(state.path, name);
      await api('/api/mkdir', { method: 'POST', json: { path: target } });
      toast(`已创建文件夹：${name}`, 'success');
      await loadList();
      refreshState(true);
    } catch (e) { toast(e.message, 'error'); }
  }

  async function renameEntry(entry) {
    if (state.readonly) return;
    const name = await promptDialog({
      eyebrow: '重命名', title: '重命名项目', label: '新名称',
      value: entry.name, confirmText: '保存', hint: '仅修改当前目录内的名称。'
    });
    if (!name || name === entry.name) return;
    if (name.includes('/') || name.includes('\\')) { toast('名称不能包含斜杠', 'error'); return; }
    try {
      const oldPath = joinPath(state.path, entry.name);
      const newPath = joinPath(state.path, name);
      await api('/api/rename', { method: 'POST', json: { path: oldPath, path2: newPath } });
      toast(`已重命名为：${name}`, 'success');
      await loadList();
      refreshState(true);
    } catch (e) { toast(e.message, 'error'); }
  }

  async function deleteEntry(entry) {
    if (state.readonly) return;
    const ok = await confirmDialog({
      eyebrow: '删除确认', title: entry.isDir ? '删除文件夹' : '删除文件',
      message: entry.isDir
        ? `将递归删除文件夹「${entry.name}」及其中的全部内容，此操作不可撤销。`
        : `将删除文件「${entry.name}」，此操作不可撤销。`,
      confirmText: '确认删除', danger: true
    });
    if (!ok) return;
    try {
      const target = joinPath(state.path, entry.name);
      await api('/api/remove', { method: 'POST', json: { path: target, recursive: !!entry.isDir } });
      toast(`已删除：${entry.name}`, 'success');
      await loadList();
      refreshState(true);
    } catch (e) { toast(e.message, 'error'); }
  }

  async function showInfoModal(entry) {
    const remote = joinPath(state.path, entry.name);
    const grid = el('div', 'info-grid');
    const row = (label, value) => {
      const r = el('div', 'info-row');
      r.appendChild(el('span', '', label));
      if (value instanceof Node) r.appendChild(value); else r.appendChild(el('span', '', value));
      grid.appendChild(r);
    };
    row('路径', remote);
    row('类型', entry.isDir ? '文件夹' : '文件');
    row('大小', entry.isDir ? '—' : formatBytes(entry.size));
    row('修改时间', formatTime(entry.mtime));
    const hashValue = el('code', '', '正在计算 SHA-256…');
    row('SHA-256', hashValue);
    const copyBtn = el('button', 'btn btn-soft', '复制 SHA-256');
    copyBtn.type = 'button';
    copyBtn.disabled = true;
    copyBtn.addEventListener('click', async () => {
      await copyText(hashValue.textContent);
      toast('已复制 SHA-256', 'success');
    });
    const foot = [{ label: '关闭', className: 'btn btn-ghost' }];
    if (!entry.isDir) {
      foot.unshift({
        label: '下载文件', className: 'btn btn-primary',
        onClick: () => { downloadEntry(entry); return true; }
      });
    }
    openModal({ eyebrow: '文件详情', title: entry.name, wide: true, body: grid, foot });
    if (!entry.isDir) {
      $('modalFoot').insertBefore(copyBtn, $('modalFoot').lastChild);
      try {
        const data = await api('/api/hash', { method: 'POST', json: { path: remote } });
        hashValue.textContent = data.sha256 || '—';
        copyBtn.disabled = false;
      } catch (e) {
        hashValue.textContent = `计算失败：${e.message}`;
      }
    } else {
      hashValue.textContent = '文件夹不计算哈希';
    }
  }

  async function hashFile(file, onProgress) {
    const hasher = new Sha256();
    const chunk = 1024 * 1024;
    let lastYield = performance.now();
    if (file.size === 0) return bytesToHex(hasher.digest());
    for (let off = 0; off < file.size; off += chunk) {
      const end = Math.min(off + chunk, file.size);
      const buf = await file.slice(off, end).arrayBuffer();
      hasher.update(new Uint8Array(buf));
      if (onProgress) onProgress(Math.round(end * 100 / file.size));
      if (performance.now() - lastYield > 40) {
        await tick(0);
        lastYield = performance.now();
      }
    }
    return bytesToHex(hasher.digest());
  }

  async function uploadFiles(fileList) {
    const files = Array.from(fileList || []);
    if (!files.length) return;
    if (state.readonly) { toast('服务端处于只读模式，无法上传', 'error'); return; }
    for (const file of files) {
      await uploadOneFile(file);
    }
    await loadList();
    refreshState(true);
  }

  async function uploadOneFile(file) {
    const item = addTransfer('upload', file.name);
    const controller = new AbortController();
    let uploadId = null;
    let cancelled = false;
    item.cancelFn = () => {
      cancelled = true;
      controller.abort();
      if (uploadId) {
        api('/api/upload/abort', { method: 'POST', json: { uploadId } }).catch(() => {});
      }
      updateTransfer(item, { status: '已取消', state: 'error', cancelFn: null });
    };
    try {
      updateTransfer(item, { status: '校验文件 0%', pct: 0 });
      const sha256 = await hashFile(file, (pct) => {
        if (!cancelled) updateTransfer(item, { status: `校验文件 ${pct}%`, pct: pct * 0.22 });
      });
      if (cancelled) throw new Error('__cancelled__');
      updateTransfer(item, { status: '准备上传…', pct: 22 });
      const target = joinPath(state.path, file.name);
      let begin;
      try {
        begin = await api('/api/upload/begin', {
          method: 'POST', json: { path: target, size: file.size, sha256, overwrite: false, resume: true }
        });
      } catch (e) {
        if (e.code === 'already_exists') {
          const ok = await confirmDialog({
            eyebrow: '文件已存在', title: '覆盖同名文件',
            message: `服务器上已存在「${target}」。是否覆盖该文件？`, confirmText: '覆盖上传', danger: true
          });
          if (!ok) throw new Error('__cancelled__');
          begin = await api('/api/upload/begin', {
            method: 'POST', json: { path: target, size: file.size, sha256, overwrite: true, resume: true }
          });
        } else throw e;
      }
      uploadId = begin.uploadId;
      const chunkSize = Number(begin.chunkSize) || state.chunkSize;
      const total = Number(begin.size) || file.size;
      let offset = Number(begin.offset) || 0;
      let index = Math.floor(offset / chunkSize);
      while (offset < total) {
        if (cancelled) throw new Error('__cancelled__');
        const end = Math.min(offset + chunkSize, total);
        const buf = await file.slice(offset, end).arrayBuffer();
        const qs = new URLSearchParams({
          uploadId: begin.uploadId, index: String(index), offset: String(offset), path: begin.path || target
        });
        let res;
        try {
          res = await fetch(`/api/upload/chunk?${qs}`, {
            method: 'POST',
            headers: { 'X-ZFT-Web': '1', 'Content-Type': 'application/octet-stream' },
            body: buf,
            signal: controller.signal
          });
        } catch (e) {
          if (cancelled || e.name === 'AbortError') throw new Error('__cancelled__');
          throw new ApiError('上传分块网络错误', 'network', 0);
        }
        const data = await parseJsonResponse(res);
        offset = Number(data.offset);
        index = Number(data.index) + 1;
        const pct = total === 0 ? 100 : Math.min(100, 22 + 75 * offset / total);
        updateTransfer(item, { status: `上传中 ${pct.toFixed(0)}%`, pct });
      }
      if (cancelled) throw new Error('__cancelled__');
      updateTransfer(item, { status: '正在提交与校验…', pct: 98 });
      const done = await api('/api/upload/commit', { method: 'POST', json: { uploadId } });
      uploadId = null;
      updateTransfer(item, { status: '上传完成', pct: 100, state: 'done', cancelFn: null });
      toast(`上传完成：${done.path || file.name}`, 'success');
    } catch (e) {
      if (cancelled || e.message === '__cancelled__') {
        updateTransfer(item, { status: '已取消', state: 'error', cancelFn: null });
      } else {
        updateTransfer(item, { status: `失败：${e.message || '未知错误'}`, state: 'error', cancelFn: null });
        toast(`上传失败：${e.message || '未知错误'}`, 'error');
      }
    }
  }

  async function downloadEntry(entry) {
    const remote = joinPath(state.path, entry.name);
    const item = addTransfer('download', entry.name);
    let downloadId = null;
    let controller = new AbortController();
    item.cancelFn = () => {
      controller.abort();
      if (downloadId) api('/api/download/end', { method: 'POST', json: { downloadId } }).catch(() => {});
      updateTransfer(item, { status: '已取消', state: 'error', cancelFn: null });
    };
    try {
      updateTransfer(item, { status: '准备下载…', pct: 0 });
      const begin = await api('/api/download/begin', { method: 'POST', json: { path: remote } });
      downloadId = begin.downloadId;
      const total = Number(begin.size) || 0;
      let index = 0;
      let offset = 0;
      const parts = [];
      const hasher = new Sha256();
      while (offset < total) {
        const qs = new URLSearchParams({ downloadId: begin.downloadId, index: String(index) });
        let res;
        try {
          res = await fetch(`/api/download/chunk?${qs}`, { headers: { 'X-ZFT-Web': '1' }, signal: controller.signal });
        } catch (e) {
          if (e.name === 'AbortError') throw new Error('__cancelled__');
          throw new ApiError('下载分块网络错误', 'network', 0);
        }
        if (!res.ok) {
          let msg = `下载失败（HTTP ${res.status}）`;
          try { const data = await res.json(); if (data.error) msg = data.error; } catch (_) {}
          throw new ApiError(msg, '', res.status);
        }
        const buf = await res.arrayBuffer();
        const bytes = new Uint8Array(buf);
        if (!bytes.length) throw new ApiError('服务端返回空分块', 'bad_offset', 0);
        const hdrOffset = res.headers.get('X-ZFT-Offset');
        if (hdrOffset !== null && Number(hdrOffset) !== offset) {
          throw new ApiError('下载分块偏移不连续', 'bad_offset', 0);
        }
        parts.push(bytes);
        hasher.update(bytes);
        offset += bytes.length;
        index++;
        const pct = total === 0 ? 100 : Math.min(100, offset * 100 / total);
        updateTransfer(item, { status: `下载中 ${pct.toFixed(0)}%`, pct });
      }
      const digest = bytesToHex(hasher.digest());
      if (begin.sha256 && digest !== String(begin.sha256).toLowerCase()) {
        throw new ApiError('下载内容 SHA-256 校验失败，已中止保存', 'hash_mismatch', 0);
      }
      await api('/api/download/end', { method: 'POST', json: { downloadId } });
      downloadId = null;
      const blob = new Blob(parts, { type: 'application/octet-stream' });
      const url = URL.createObjectURL(blob);
      const a = el('a');
      a.href = url;
      a.download = baseName(begin.path || remote) || entry.name;
      document.body.appendChild(a);
      a.click();
      a.remove();
      setTimeout(() => URL.revokeObjectURL(url), 8000);
      updateTransfer(item, { status: '下载完成', pct: 100, state: 'done', cancelFn: null });
      toast(`下载完成：${a.download}`, 'success');
      refreshState(true);
    } catch (e) {
      if (downloadId) api('/api/download/end', { method: 'POST', json: { downloadId } }).catch(() => {});
      if (e.name === 'AbortError' || e.message === '__cancelled__') {
        updateTransfer(item, { status: '已取消', state: 'error', cancelFn: null });
      } else {
        updateTransfer(item, { status: `失败：${e.message || '未知错误'}`, state: 'error', cancelFn: null });
        toast(`下载失败：${e.message || '未知错误'}`, 'error');
      }
    }
  }

  // ---------------------------------------------------------------------------
  // Navigation helpers
  // ---------------------------------------------------------------------------
  function setMobileSidebarOpen(open) {
    const sb = document.querySelector('.sidebar');
    const backdrop = $('sidebarBackdrop');
    if (sb) sb.classList.toggle('open', !!open);
    if (backdrop) backdrop.hidden = !open;
    const menuBtn = $('mobileMenuBtn');
    if (menuBtn) menuBtn.setAttribute('aria-expanded', open ? 'true' : 'false');
  }

  function closeMobileSidebar() {
    setMobileSidebarOpen(false);
  }

  function bindEvents() {
    $('themeLoginBtn').addEventListener('click', toggleTheme);
    $('themeAppBtn').addEventListener('click', toggleTheme);
    $('loginForm').addEventListener('submit', doLogin);
    $('togglePassword').addEventListener('click', () => {
      const input = $('loginPassword');
      const show = input.type === 'password';
      input.type = show ? 'text' : 'password';
      $('togglePassword').textContent = show ? '隐藏' : '显示';
      input.focus();
    });
    $('loginClientsBtn').addEventListener('click', showClientsModal);
    $('sideClientsBtn').addEventListener('click', () => { closeMobileSidebar(); showClientsModal(); });
    $('quickClientsBtn').addEventListener('click', showClientsModal);
    $('sideInfoBtn').addEventListener('click', () => { closeMobileSidebar(); showAboutModal(); });
    $('aboutBtn').addEventListener('click', showAboutModal);
    $('logoutBtn').addEventListener('click', doLogout);
    $('refreshBtn').addEventListener('click', () => { loadList(); refreshState(true); });
    $('newFolderBtn').addEventListener('click', newFolder);
    $('uploadBtn').addEventListener('click', () => $('fileInput').click());
    $('emptyUploadBtn').addEventListener('click', () => $('fileInput').click());
    $('fileInput').addEventListener('change', (e) => {
      const files = e.target.files;
      uploadFiles(files);
      e.target.value = '';
    });
    $('searchInput').addEventListener('input', (e) => {
      state.filter = e.target.value || '';
      renderList();
    });
    $('mobileMenuBtn').addEventListener('click', () => {
      const sb = document.querySelector('.sidebar');
      setMobileSidebarOpen(!(sb && sb.classList.contains('open')));
    });
    $('sidebarCloseBtn').addEventListener('click', closeMobileSidebar);
    $('sidebarBackdrop').addEventListener('click', closeMobileSidebar);
    $('dockToggleBtn').addEventListener('click', () => {
      const dock = $('transferDock');
      const collapsed = dock.classList.toggle('collapsed');
      $('dockToggleBtn').textContent = collapsed ? '+' : '–';
    });
    $('modalCloseBtn').addEventListener('click', closeModal);
    $('modalBackdrop').addEventListener('mousedown', (e) => {
      if (e.target === $('modalBackdrop')) closeModal();
    });
    document.addEventListener('keydown', (e) => {
      if (e.key === 'Escape') {
        const sb = document.querySelector('.sidebar');
        if (sb && sb.classList.contains('open')) {
          e.preventDefault();
          closeMobileSidebar();
          return;
        }
        if (!$('modalBackdrop').hidden) { e.preventDefault(); closeModal(); return; }
      }
      if (e.key === '/' && $('appView').hidden === false && !['INPUT', 'TEXTAREA'].includes(document.activeElement.tagName)) {
        e.preventDefault();
        $('searchInput').focus();
      }
    });
    document.querySelectorAll('.nav-item[data-nav="files"]').forEach((b) => {
      b.addEventListener('click', () => { closeMobileSidebar(); window.scrollTo({ top: 0, behavior: 'smooth' }); });
    });
    window.addEventListener('resize', () => { if (window.innerWidth > 880) closeMobileSidebar(); });
  }

  async function boot() {
    initIcons();
    initTheme();
    bindEvents();
    loadPublicMeta();
    try {
      const session = await api('/api/auth/session', { noAuthRedirect: true });
      showApp(session);
    } catch (_) {
      showLogin();
    }
  }

  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', boot);
  else boot();
})();