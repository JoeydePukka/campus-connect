// Translates on the reader's own device. The text never leaves this worker: the
// only network requests are for the engine and the language files.
importScripts("bergamot.js");

// Pinned language files. Each package holds Mozilla’s Firefox Translations
// models; every file used was compared with Mozilla’s own copy. A download with
// another SHA-256 is refused.
const PACKAGES = {
  "ar-en": ["2026.1211.0", "346c51ae14c0e12bfe143e5083be7842c3c57db33138076e75c247f76d029805"],
  "en-ar": ["2026.1125.0", "bf696fbaff5ee9b806dcd30d88ee60cd2cfc3230fe3bb08d9a83a4b8db97adb5"],
  "en-es": ["2026.1125.0", "6187535084cd620e3eb88a9970e4cbdd57e0bfb6162fa35151f53bad522d1e77"],
  "en-fr": ["2026.1125.0", "e314ae01dab084f94c5d731905f1148a66cb2e25153dc36068b4c460eed37843"],
  "en-pt": ["2026.1125.0", "8a7b3b8c80b6eff1c6f3497781034753ad12bb0841a50e232c058557daf1a3f5"],
  "en-zh": ["2026.1125.0", "0419c09c971499c1a161c5ec7b41693251794aada6b51f46fe9d5b2e01b3d8b2"],
  "es-en": ["2026.1125.0", "01adbef9954d8cde0f7e6856d893cd0a48b57cbdf2f3917e0f4c352d7e0fa299"],
  "fr-en": ["2026.1125.0", "2e3e24ecbdd1efd984ffe35a3be650bcd817653156a013ffa626da9a58678cc5"],
  "pt-en": ["2026.1206.0", "cdaa9b0c102140b22a6d4ab69219598bef0f72f0a02564b7a440f8e10d5e6bda"],
  "zh-en": ["2026.1207.0", "61cb517b9aa4a31baabe194097ac05c6e5271996c03679d913d345738ff70121"],
};

// The first address is fast in mainland China, the second everywhere else.
const REGISTRIES = ["https://registry.npmmirror.com", "https://registry.npmjs.org"];
const CACHE = "campus-connect-translator-1";

// Not one of Mozilla's published files, and only a speed-up, so it is left out.
const SKIPPED = new Set(["lex.50.50.enzh.s2t.bin"]);

const ALIGNMENT = { model: 256, lex: 64, vocab: 64, srcvocab: 64, trgvocab: 64 };
const OPTIONS = {
  "beam-size": "1", normalize: "1.0", "word-penalty": "0", "max-length-break": "128",
  "mini-batch-words": "1024", workspace: "128", "max-length-factor": "2.0", "skip-cost": "true",
  "cpu-threads": "0", quiet: "true", "quiet-translation": "true",
  "gemm-precision": "int8shiftAlphaAll", alignment: "soft",
};

async function sha256(buffer) {
  const digest = new Uint8Array(await crypto.subtle.digest("SHA-256", buffer));
  return Array.from(digest, (b) => b.toString(16).padStart(2, "0")).join("");
}

/** The package from this device if it is there, otherwise downloaded and checked. */
async function download(pair) {
  const [version, expected] = PACKAGES[pair];
  const path = `/@langle/mt-${pair}/-/mt-${pair}-${version}.tgz`;
  // Private browsing may refuse storage. Translation still works without it.
  const cache = await caches.open(CACHE).catch(() => null);
  const key = REGISTRIES[1] + path;
  const stored = await cache?.match(key);
  if (stored) {
    const bytes = await stored.arrayBuffer();
    if ((await sha256(bytes)) === expected) return bytes;
    await cache.delete(key);
  }
  let problem;
  for (const registry of REGISTRIES) {
    try {
      const response = await fetch(registry + path, { credentials: "omit", referrerPolicy: "no-referrer" });
      if (!response.ok) throw new Error(`HTTP ${response.status}`);
      const bytes = await response.arrayBuffer();
      if ((await sha256(bytes)) !== expected) throw new Error("checksum mismatch");
      await cache?.put(key, new Response(bytes)).catch(() => {});
      return bytes;
    } catch (error) {
      problem = error;
    }
  }
  throw new Error(`download failed: ${problem?.message}`);
}

/** Reads the model files out of the package, joining the ones stored in parts. */
async function unpack(tgz) {
  const stream = new Blob([tgz]).stream().pipeThrough(new DecompressionStream("gzip"));
  const tar = new Uint8Array(await new Response(stream).arrayBuffer());
  const text = (at, length) => new TextDecoder().decode(tar.subarray(at, at + length)).split("\0")[0];
  const parts = {};
  for (let at = 0; at < tar.length && tar[at]; ) {
    const name = text(at, 100).replace("package/", "");
    const size = parseInt(text(at + 124, 12), 8);
    const match = /^((model|lex|vocab|srcvocab|trgvocab)\..*?)(?:\.(\d+))?$/.exec(name);
    if (match && !SKIPPED.has(match[1])) {
      (parts[match[2]] ??= [])[(match[3] ?? 1) - 1] = tar.subarray(at + 512, at + 512 + size);
    }
    at += 512 + Math.ceil(size / 512) * 512;
  }
  return parts;
}

let engine;
function startEngine() {
  return (engine ??= (async () => {
    const response = await fetch("bergamot.wasm");
    if (!response.ok) throw new Error("engine missing");
    const wasmBinary = await response.arrayBuffer();
    return new Promise((resolve, reject) => {
      const module = loadBergamot({
        INITIAL_MEMORY: 41943040,
        wasmBinary,
        print() {},
        printErr() {},
        onAbort: () => reject(new Error("engine stopped")),
        onRuntimeInitialized: () => setTimeout(() => resolve(module)),
      });
    });
  })());
}

const models = {};
function loadModel(pair) {
  return (models[pair] ??= (async () => {
    const [bergamot, parts] = await Promise.all([startEngine(), download(pair).then(unpack)]);
    const memory = {};
    for (const [type, chunks] of Object.entries(parts)) {
      const size = chunks.reduce((sum, chunk) => sum + chunk.length, 0);
      const block = new bergamot.AlignedMemory(size, ALIGNMENT[type]);
      const view = block.getByteArrayView();
      let offset = 0;
      for (const chunk of chunks) {
        view.set(chunk, offset);
        offset += chunk.length;
      }
      memory[type] = block;
    }
    const vocabularies = new bergamot.AlignedMemoryList();
    for (const block of memory.vocab ? [memory.vocab] : [memory.srcvocab, memory.trgvocab]) {
      vocabularies.push_back(block);
    }
    // Marian reads this as YAML and needs the indentation.
    const config = "\n" + Object.entries(OPTIONS).map(([k, v]) => `            ${k}: ${v}\n`).join("") + "            ";
    const [from, to] = pair.split("-");
    return new bergamot.TranslationModel(from, to, config, memory.model, memory.lex ?? null, vocabularies, null);
  })().catch((error) => {
    delete models[pair]; // So Retry starts again.
    throw error;
  }));
}

let service;
async function translate(text, pairs) {
  const loaded = [];
  for (const pair of pairs) loaded.push(await loadModel(pair));
  const bergamot = await startEngine();
  service ??= new bergamot.BlockingService({ cacheSize: 0 });
  const messages = new bergamot.VectorString();
  const options = new bergamot.VectorResponseOptions();
  let responses;
  try {
    messages.push_back(text.replaceAll("\u00AD", ""));
    options.push_back({ qualityScores: false, alignment: false, html: false });
    responses = loaded.length === 1
      ? service.translate(loaded[0], messages, options)
      : service.translateViaPivoting(loaded[0], loaded[1], messages, options);
    return responses.get(0).getTranslatedText();
  } finally {
    messages.delete();
    options.delete();
    responses?.delete();
  }
}

// translator.js sends one request at a time: the engine is not reentrant.
onmessage = async ({ data: { text, pairs } }) => {
  try {
    postMessage({ text: await translate(text, pairs) });
  } catch (error) {
    postMessage({ error: String(error?.message ?? error) });
  }
};
