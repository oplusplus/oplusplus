// Runs programs in the built playground module: node web/test.mjs, after web/build.sh.
import assert from 'node:assert';
import { readFileSync } from 'node:fs';
const site = new URL('../website/public/', import.meta.url);
const module = new WebAssembly.Module(readFileSync(new URL('opp.wasm', site)));
let out, code;
globalThis.postMessage = m => { for (const [fd, s] of m.out ?? []) out[fd] += s; code = m.code ?? code; };
(0, eval)(readFileSync(new URL('playground.js', site), 'utf8').replace('onmessage =', 'globalThis.onmessage ='));
async function run(source, how) { out = { 1: '', 2: '' }; await onmessage({ data: { module, source, how } }); return [code, out[1], out[2]]; }

assert.deepEqual(await run('print("é", 7 // 2, 2 ^ 10)'), [0, 'é\t3\t1024.0\n', '']);
assert.deepEqual(await run('local n: number = 7 n += 1 print(`{n // 3}`, vector.one * n)', 3), [0, '2\t8, 8, 8\n', '']);
assert.match((await run('local x x.y = 1'))[2], /^playground:1: attempt to index a nil value/);
assert.equal((await run('os.exit(3)'))[0], 3);
assert.match((await run('while true do print(("x"):rep(99)) end'))[2], /too much output/);
assert.equal((await run('local function g() return (("x"):gsub("x", g)) end print(pcall(g))'))[1], 'false\tC stack overflow\n');
// An engine that takes no new modules, at once or after some, or has no room for them: the interpreter goes on.
const work = `local function f(a) if a % 3 == 0 then return a end return a + 0.5 end
  local n = 0 for k = 1, 60 do for i = 1, 100000 do n = n + f(i) end end print(n)`;
const { Module } = WebAssembly, { grow } = WebAssembly.Table.prototype;
let made;
for (const limit of [Infinity, 0, 1, 2]) {
  made = 0;
  WebAssembly.Module = function (b) { if (++made > limit) throw new RangeError('refused'); return new Module(b); };
  assert.deepEqual(await run(work), [0, '300005000010.0\n', '']);
  assert(limit === Infinity ? made > 2 : made === limit + 2, `${made} modules, ${limit} allowed`);
}
WebAssembly.Module = Module; made = 0;
WebAssembly.Table.prototype.grow = () => { made++; throw new RangeError('full'); };
assert.deepEqual(await run(work), [0, '300005000010.0\n', '']);
assert(made === 1);
WebAssembly.Table.prototype.grow = grow;
console.log('playground ok');
