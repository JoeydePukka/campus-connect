// Rebuilds a JPEG from the parts needed to draw it. Everything else is dropped:
// camera, time and location (EXIF, XMP, IPTC), comments, embedded previews and
// anything appended after the picture. No Deno imports, so it runs in tests.

export const MAX_BYTES = 1_000_000;
const MAX_SIDE = 4096;

export class PhotoError extends Error {}

export type Photo = { bytes: Uint8Array<ArrayBuffer>; width: number; height: number };

const isFrame = (m: number) => m >= 0xc0 && m <= 0xcf && m !== 0xc4 && m !== 0xc8 && m !== 0xcc;
// Tables the picture is decoded with: Huffman, arithmetic, quantisation, restart interval.
const isTable = (m: number) => m === 0xc4 || m === 0xcc || m === 0xdb || m === 0xdd;

export function clean(input: Uint8Array): Photo {
  const bad = (why: string) => new PhotoError(why);
  if (input.length > MAX_BYTES) throw bad("too large");
  if (input[0] !== 0xff || input[1] !== 0xd8) throw bad("not a JPEG");
  const keep: Uint8Array[] = [input.subarray(0, 2)];
  let at = 2, width = 0, height = 0, scans = 0;
  while (true) {
    if (input[at] !== 0xff) throw bad("damaged");
    while (input[at + 1] === 0xff) at++; // padding
    const marker = input[at + 1];
    if (marker === undefined) throw bad("cut off");
    if (marker === 0xd9) break;
    const length = (input[at + 2] << 8) | input[at + 3];
    let end = at + 2 + length;
    if (!(length >= 2) || end > input.length) throw bad("cut off");
    const part = input.subarray(at, end);

    if (marker === 0xda) {
      if (!width) throw bad("damaged");
      // Picture data runs until a marker that is neither a stuffed 0xFF nor a restart.
      while (end < input.length &&
        !(input[end] === 0xff && input[end + 1] !== 0 && !(input[end + 1] >= 0xd0 && input[end + 1] <= 0xd7))) end++;
      if (end >= input.length) throw bad("cut off");
      keep.push(input.subarray(at, end));
      scans++;
    } else if (isFrame(marker)) {
      if (width || length < 11) throw bad("damaged");
      height = (part[5] << 8) | part[6];
      width = (part[7] << 8) | part[8];
      if (!width || !height || width > MAX_SIDE || height > MAX_SIDE) throw bad("unsupported size");
      keep.push(part);
    } else if (isTable(marker)) {
      keep.push(part);
    } else if (marker === 0xee && length === 14 && String.fromCharCode(...part.subarray(4, 9)) === "Adobe") {
      keep.push(part); // Says how colours are stored. Fixed size, no free text.
    } else if (!((marker >= 0xe0 && marker <= 0xef) || marker === 0xfe)) {
      throw bad("unsupported");
    }
    at = end;
  }
  if (!scans) throw bad("no picture");
  keep.push(new Uint8Array([0xff, 0xd9]));
  const bytes = new Uint8Array(keep.reduce((n, p) => n + p.length, 0));
  let to = 0;
  for (const p of keep) { bytes.set(p, to); to += p.length; }
  return { bytes, width, height };
}

/// The request's body, or null as soon as it is longer than [max]. Counts what
/// arrives, because a request need not say its length, and need not tell the truth.
export async function readUpTo(req: Request, max: number): Promise<Uint8Array | null> {
  if (Number(req.headers.get("Content-Length") ?? 0) > max) return null;
  const all = new Uint8Array(max);
  let length = 0;
  // Leaving the loop early cancels the rest of the body.
  for await (const part of req.body ?? []) {
    if (length + part.length > max) return null;
    all.set(part, length);
    length += part.length;
  }
  return all.slice(0, length);
}
