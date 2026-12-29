import assert from "node:assert/strict";
import { test } from "node:test";
import { clean, MAX_BYTES, PhotoError, readUpTo } from "../functions/photos/core.ts";

const bytes = (...parts: (number[] | string | Uint8Array)[]) =>
  new Uint8Array(parts.flatMap((p) => typeof p === "string" ? [...new TextEncoder().encode(p)] : [...p]));
const part = (marker: number, ...body: (number[] | string)[]) => {
  const b = bytes(...body);
  return bytes([0xff, marker, (b.length + 2) >> 8, (b.length + 2) & 255], b);
};
const SOI = [0xff, 0xd8], EOI = [0xff, 0xd9];
const table = part(0xdb, [0, 1, 2, 3]);
const frame = part(0xc0, [8, 0, 60, 0, 80, 1, 1, 0x11, 0]);
// A stuffed 0xFF and a restart marker are part of the picture.
const scan = bytes(part(0xda, [1, 1, 0, 0, 63, 0]), [1, 2, 0xff, 0, 3, 0xff, 0xd3, 4]);
const huffman = part(0xc4, [0, 9, 9]);
const plain = bytes(SOI, table, frame, scan, huffman, scan, EOI);

test("keeps the picture and drops everything that could identify someone", () => {
  const adobe = part(0xee, "Adobe", [0, 100, 0, 0, 0, 0, 1]);
  const dirty = bytes(SOI, part(0xe0, "JFIF\0preview"), part(0xe1, "Exif\0\0GPS 30.0,120.5"),
    part(0xe1, "http://ns.adobe.com/xap/1.0/\0author"), part(0xed, "Photoshop 3.0 caption"), part(0xee, "Adobe long secret"),
    adobe, part(0xfe, "comment"), table, [0xff, 0xff], frame, part(0xe5, "late"), scan, part(0xfe, "between"),
    huffman, scan, EOI, "appended secret");
  const { bytes: out, width, height } = clean(dirty);
  assert.deepEqual([width, height], [80, 60]);
  assert.deepEqual(out, bytes(SOI, adobe, table, frame, scan, huffman, scan, EOI));
  assert.ok(!/Exif|GPS|author|caption|comment|secret|late|between|JFIF/.test(Buffer.from(out).toString("latin1")));
});

test("a clean picture is unchanged, and cleaning twice changes nothing", () => {
  assert.deepEqual(clean(plain).bytes, plain);
  assert.deepEqual(clean(clean(plain).bytes).bytes, plain);
});

test("refuses anything that is not a whole, reasonable JPEG", () => {
  const huge = part(0xc0, [8, 0xff, 0xff, 0, 80, 1, 1, 0x11, 0]);
  for (const [why, input] of Object.entries({
    empty: bytes(), png: bytes([0x89], "PNG"), html: bytes("<script>"), soi: bytes(SOI),
    noPicture: bytes(SOI, table, frame, EOI), scanFirst: bytes(SOI, scan, EOI), twoFrames: bytes(SOI, frame, frame, scan, EOI),
    huge: bytes(SOI, huge, scan, EOI), garbage: bytes(SOI, "xxxx", plain), badLength: bytes(SOI, [0xff, 0xdb, 0, 0], frame, scan, EOI),
    unknown: bytes(SOI, part(0xf0, "x"), frame, scan, EOI), tooBig: new Uint8Array(MAX_BYTES + 1),
  })) assert.throws(() => clean(input), PhotoError, why);
  // Cut off anywhere, it is refused rather than half stored.
  for (let n = 0; n < plain.length; n++) assert.throws(() => clean(plain.subarray(0, n)), PhotoError, `${n} bytes`);
});

test("an upload that hides its size is cut off at the limit", async () => {
  const request = (body: BodyInit, headers = {}) =>
    new Request("http://x.test", { method: "POST", body, headers, duplex: "half" } as RequestInit);
  let sent = 0, stopped = false;
  const endless = new ReadableStream<Uint8Array>({
    pull(c) { sent += 100_000; c.enqueue(new Uint8Array(100_000)); },
    cancel() { stopped = true; },
  });
  const hidden = request(endless);
  assert.equal(hidden.headers.get("Content-Length"), null);
  assert.equal(await readUpTo(hidden, MAX_BYTES), null);
  assert.ok(stopped && sent <= MAX_BYTES + 300_000, `${sent} bytes accepted`);

  assert.equal(await readUpTo(request("x", { "Content-Length": `${MAX_BYTES + 1}` }), MAX_BYTES), null);
  assert.equal(await readUpTo(request("x".repeat(11)), 10), null);
  assert.deepEqual(await readUpTo(request("x".repeat(10)), 10), bytes("x".repeat(10)));
  assert.deepEqual(await readUpTo(new Request("http://x.test", { method: "POST" }), 10), bytes());
});
