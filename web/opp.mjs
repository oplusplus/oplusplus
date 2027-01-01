#!/usr/bin/env node
// Runs Lua files in the playground's module. OPP_WASM names another module.
// node web/opp.mjs [--opp | --lua51 | --luajit | --luau] [-joff] [-m IGNORED] FILE ARGUMENTS...: as `opp` would, with LUA_INIT=@FILE and the Lua files of LUA_PATH, or of this folder.
// node web/opp.mjs --browser COMMAND: a browser runs what standard input lists, a JSON list of such lists of arguments; prints [code, output, ms] of each.
import { readFileSync, readdirSync, writeSync, existsSync } from 'node:fs';
import { createServer } from 'node:http';
import { spawn } from 'node:child_process';
const site = new URL('../website/public/', import.meta.url), wasm = process.env.OPP_WASM ?? new URL('opp.wasm', site);
// Here a module that the engine refuses is a mistake. On the page the program would go on without a compiler.
const worker = 'globalThis.OPP_DEBUG = 1;' + readFileSync(new URL('playground.js', site), 'utf8');
const quoted = b => '"' + b.toString('latin1').replace(/[^ !#-[\]-~]/g, c => '\\' + String(c.charCodeAt()).padStart(3, '0')) + '"';

function job(args) {
  let how = 0, i = 0;
  for (; args[i]?.[0] === '-'; i++) {
    if (args[i] === '--lua51') how = how & 4 | 1;
    else if (args[i] === '--luajit') how = how & 4 | 2;
    else if (args[i] === '--luau') how |= 3;
    else if (args[i] === '--opp') how |= 8;
    else if (args[i] === '-joff') how |= 4;
    else if (args[i] === '-m') i++;
  }
  const [file, ...rest] = args.slice(i);
  if (file.endsWith('.luau')) how |= 3;
  if (file.endsWith('.opp')) how |= 8;
  let source = readFileSync(file);
  if ((how & 3) === 3) return { source, how, name: ['@' + file, ...rest].join('\0') }; // no files there, and no `arg`
  // All in the first line, so that line numbers stay. The script itself is not there, only a file for `arg[0]`.
  let first = `arg = { [0] = "/tmp/script", ${rest.map(a => quoted(Buffer.from(a)))} } do local f = io.open(arg[0], "w") f:write("script") f:close() end `;
  for (const p of (process.env.LUA_PATH ?? './?.lua').split(';')) if (p.endsWith('/?.lua') && existsSync(p.slice(0, -6))) for (const f of readdirSync(p.slice(0, -6), { recursive: p !== './?.lua' }))
    if (f.endsWith('.lua')) first += `package.preload[${quoted(Buffer.from(f.slice(0, -4).replaceAll('/', '.').replace(/\.init$/, '')))}] = function(...) return assert((loadstring or load)(${quoted(readFileSync(p.slice(0, -5) + f))}, "@${f}"))(...) end `;
  if (process.env.LUA_INIT?.[0] === '@') first += `assert((loadstring or load)(${quoted(readFileSync(process.env.LUA_INIT.slice(1)))}, "=init"))() `;
  if (source.subarray(0, 3).equals(Buffer.from([0xef, 0xbb, 0xbf]))) source = source.subarray(3);
  if (source[0] === 0x23) first += '--'; // `#!/usr/bin/env opp`
  if (source[0] !== 27) source = Buffer.concat([Buffer.from(first), source]);
  return { source, how, name: ['@' + file, ...rest].join('\0') };
}

if (process.argv[2] !== '--browser') {
  globalThis.postMessage = ({ out = [], code }) => {
    for (const [fd, s] of out) for (let b = Buffer.from(s, 'latin1'); b.length;) try { b = b.subarray(writeSync(fd, b)); } catch (e) { if (e.code !== 'EAGAIN') throw e; }
    if (code !== undefined) process.exitCode = code;
  };
  (0, eval)(worker.replace('onmessage =', 'globalThis.onmessage ='));
  await onmessage({ data: { ...job(process.argv.slice(2)), module: new WebAssembly.Module(readFileSync(wasm)), max: Infinity, coding: 'x-user-defined' } }); // the low byte of each character is what was written
} else {
  const jobs = JSON.parse(readFileSync(0)), page = `<script type=module>
    const module = await WebAssembly.compileStreaming(fetch('/opp.wasm')), all = [];
    for (let i = 0; i < ${jobs.length}; i++) {
      const head = await fetch('/job/' + i), source = new Uint8Array(await head.arrayBuffer()), w = new Worker('/playground.js'), start = performance.now();
      let out = '';
      const code = await new Promise(done => {
        const end = setTimeout(() => done(null), 100000);
        w.onmessage = ({ data: m }) => { for (const [, s] of m.out ?? []) out += s; if (m.code !== undefined) { clearTimeout(end); done(m.code); } };
        w.onerror = e => done('worker: ' + e.message);
        w.postMessage({ module, source, how: +head.headers.get('x-how'), name: decodeURIComponent(head.headers.get('x-name')), max: Infinity });
      });
      w.terminate();
      all.push([code, out, performance.now() - start]);
    }
    await fetch('/done', { method: 'POST', body: JSON.stringify(all) });</script>`;
  const server = createServer((q, r) => {
    if (q.url === '/') r.setHeader('content-type', 'text/html').end(page);
    else if (q.url === '/opp.wasm') r.setHeader('content-type', 'application/wasm').end(readFileSync(wasm));
    else if (q.url === '/playground.js') r.setHeader('content-type', 'text/javascript').end(worker);
    else if (q.url.startsWith('/job/')) { const j = job(jobs[q.url.slice(5)]); r.setHeader('x-how', j.how).setHeader('x-name', encodeURIComponent(j.name)).end(j.source); }
    else if (q.url === '/done') { const parts = []; q.on('data', d => parts.push(d)).on('end', () => { r.end(); browser.kill(); server.close(); process.stdout.write(Buffer.concat(parts)); }); }
    else r.writeHead(404).end();
  });
  let browser;
  server.listen(0, '127.0.0.1', () => { browser = spawn('/bin/sh', ['-c', `exec ${process.argv[3]} http://127.0.0.1:${server.address().port}/`], { stdio: ['ignore', 'ignore', 'ignore'] }); });
}
