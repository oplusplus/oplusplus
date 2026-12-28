// encode.mjs FILE: does each module in it, from tests/encode.sh, give 1? See `web` in tests/encode/main.blood.
import { readFileSync } from 'node:fs';
const wat = (...b) => new WebAssembly.Instance(new WebAssembly.Module(new Uint8Array(b.flat())), { e: { m } }).exports.f;
const m = new WebAssembly.Memory({ initial: 2 }), t = new WebAssembly.Table({ element: 'anyfunc', initial: 2 }), head = [0, 0x61, 0x73, 0x6d, 1, 0, 0, 0];
const memory = [2, 8, 1, 1, 0x65, 1, 0x6d, 2, 0, 0], out = [3, 2, 1, 0, 7, 5, 1, 1, 0x66, 0, 0];
// (a) => { i32[a] += 1 } and (n, a, b) => n * a - b
t.set(0, wat(head, [1, 5, 1, 0x60, 1, 0x7f, 0], memory, out, [10, 17, 1, 15, 0, 0x20, 0, 0x20, 0, 0x28, 2, 0, 0x41, 1, 0x6a, 0x36, 2, 0, 0x0b]));
t.set(1, wat(head, [1, 8, 1, 0x60, 3, 0x7f, 0x7c, 0x7c, 1, 0x7c], memory, out, [10, 13, 1, 11, 0, 0x20, 0, 0xb8, 0x20, 1, 0xa2, 0x20, 2, 0xa1, 0x0b]));
let bad = 0, n = 0;
for (const line of readFileSync(process.argv[2], 'utf8').trim().split('\n')) {
  const [, name, hex] = line.split('\t');
  new Uint8Array(m.buffer).fill(0);
  n++;
  let r;
  try { r = new WebAssembly.Instance(new WebAssembly.Module(Buffer.from(hex, 'hex')), { e: { m, t } }).exports.f(64); } catch (err) { r = err.message; }
  if (r !== 1) { bad++; console.log(`FAIL ${name}: ${r}`); }
}
console.log(bad ? `${bad} of ${n} modules are wrong` : `${n} WebAssembly modules do what they should`);
process.exit(bad || n < 400 ? 1 : 0);
