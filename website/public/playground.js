// Runs one Lua program and ends. The page starts a new worker for each run, so Stop can always end it.
const MAX = 1 << 20; // characters of output shown

onmessage = async ({ data: { module, source, how = 0, name = '', max = MAX, coding } }) => {
  let out = [], size = 0, writes = 0, sent = 0, memory, table, first, free = 0;
  const text = { 1: new TextDecoder(coding), 2: new TextDecoder(coding) };
  const flush = () => { if (out.length) postMessage({ out }); out = []; sent = Date.now(); };
  class Exit { constructor(code) { this.code = code; } }
  const env = {
    page_write(fd, at, n) {
      const s = text[fd].decode(new Uint8Array(memory.buffer, at >>> 0, Number(n)), { stream: true });
      size += s.length;
      out.push([fd, size > max ? s.slice(0, Math.max(0, s.length - size + max)) : s]);
      if (size > max) { out.push([2, '\n(stopped: too much output)\n']); throw new Exit(1); }
      // Nothing can be sent later if the program then loops without output, so only floods are sent in batches.
      if (++writes < 1000 || Date.now() - sent > 50) flush();
    },
    page_wall_ms: Date.now,
    page_clock_us: () => performance.now() * 1000,
    page_zone: ms => -60 * new Date(ms).getTimezoneOffset(),
    page_add(at, n) {
      if (!n) { while (free > first) table.set(--free, null); free = 0; return 0; } // all of them are given back
      const make = () => new WebAssembly.Instance(new WebAssembly.Module(new Uint8Array(memory.buffer, at >>> 0, Number(n))), { e: { m: memory, t: table } }).exports.f;
      try {
        let f;
        try { f = make(); } catch {
          // Firefox has room for 16,000 modules and does not look for ones that nobody uses, unless there are large buffers to give back.
          for (let i = 0; i < 4; i++) new ArrayBuffer(1 << 28);
          f = make();
        }
        if (!free) free = first;
        if (free === table.length) table.grow(64);
        table.set(free, f);
        return free++;
      } catch (err) { if (globalThis.OPP_DEBUG) throw err; return 0; }
    },
    page_exit(code) { throw new Exit(code); },
  };
  let code;
  try {
    const { exports: e } = await WebAssembly.instantiate(module, { env });
    memory = e.memory;
    table = e.__indirect_function_table;
    first = table.length;
    e.__wasm_call_ctors();
    const put = s => { // text, or bytes as they are
      const bytes = typeof s === 'string' ? new TextEncoder().encode(s) : s;
      const at = e.blood_alloc(bytes.length || 1, 16) >>> 0;
      new Uint8Array(memory.buffer, at, bytes.length).set(bytes);
      return [at, bytes.length];
    };
    code = e.opp_run(...put(source), how, ...put(name));
  } catch (err) {
    code = err instanceof Exit ? err.code : 1;
    if (!(err instanceof Exit)) out.push([2, `\nO++ stopped: out of memory, or calls nested too deeply (${err.message})\n`]);
  }
  for (const fd of [1, 2]) { const s = text[fd].decode(); if (s) out.push([fd, s]); } // half a character at the end
  flush();
  postMessage({ code });
};
