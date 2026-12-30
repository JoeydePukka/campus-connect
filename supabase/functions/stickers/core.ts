// Checks a sticker and rebuilds it from the parts needed to draw it. No Deno
// imports, so it runs in tests.
import { clean as cleanJpeg, PhotoError } from "../photos/core.ts";

/// Room for a full 320 by 320 picture with transparency, even uncompressed.
export const MAX_BYTES = 450_000;
export const MAX_SIDE = 512;

export type Sticker = { bytes: Uint8Array<ArrayBuffer>; type: "image/png" | "image/jpeg"; width: number; height: number };

const SIGNATURE = [0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a];
// Size, palette, transparency, picture, end. Text, time, EXIF, colour profiles
// and the frames of a moving PNG are dropped.
const KEEP = new Set(["IHDR", "PLTE", "tRNS", "IDAT", "IEND"]);

export function clean(input: Uint8Array): Sticker {
  if (input.length > MAX_BYTES) throw new PhotoError("too large");
  const sticker: Sticker = SIGNATURE.every((b, i) => input[i] === b)
    ? cleanPng(input)
    : { ...cleanJpeg(input), type: "image/jpeg" };
  if (sticker.width > MAX_SIDE || sticker.height > MAX_SIDE) throw new PhotoError("unsupported size");
  return sticker;
}

function cleanPng(input: Uint8Array): Sticker {
  const view = new DataView(input.buffer, input.byteOffset, input.byteLength);
  const keep = [input.subarray(0, 8)];
  let at = 8, width = 0, height = 0, picture = false;
  while (true) {
    if (at + 12 > input.length) throw new PhotoError("cut off");
    const length = view.getUint32(at), end = at + 12 + length;
    if (end > input.length) throw new PhotoError("cut off");
    const name = String.fromCharCode(...input.subarray(at + 4, at + 8));
    if ((at === 8) !== (name === "IHDR")) throw new PhotoError("damaged");
    if (KEEP.has(name)) {
      if (crc32(input.subarray(at + 4, end - 4)) !== view.getUint32(end - 4)) throw new PhotoError("damaged");
      keep.push(input.subarray(at, end));
    } else if (!(input[at + 4] & 0x20)) {
      throw new PhotoError("unsupported"); // Needed to draw it, and unknown.
    }
    if (name === "IHDR") {
      if (length !== 13) throw new PhotoError("damaged");
      width = view.getUint32(at + 8);
      height = view.getUint32(at + 12);
      if (!width || !height) throw new PhotoError("damaged");
    }
    if (name === "IDAT") picture = true;
    at = end;
    if (name === "IEND") break; // Whatever follows is left behind.
  }
  if (!picture) throw new PhotoError("no picture");
  const bytes = new Uint8Array(keep.reduce((n, p) => n + p.length, 0));
  let to = 0;
  for (const p of keep) { bytes.set(p, to); to += p.length; }
  return { bytes, type: "image/png", width, height };
}

function crc32(data: Uint8Array): number {
  let crc = ~0;
  for (const byte of data) {
    crc ^= byte;
    for (let i = 0; i < 8; i++) crc = (crc >>> 1) ^ (crc & 1 ? 0xedb88320 : 0);
  }
  return ~crc >>> 0;
}

/// What a request to open a sticker asks for, or null if it makes no sense.
export function wanted(query: URLSearchParams): { type: "own" | "comment" | "anonymous_comment"; id: string } | null {
  const type = query.get("type"), id = query.get("id") ?? "";
  if (type !== "own" && type !== "comment" && type !== "anonymous_comment") return null;
  return /^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$/.test(id) ? { type, id } : null;
}
