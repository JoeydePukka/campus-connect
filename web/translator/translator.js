// Called from Dart. Starts the translation worker when first needed and stops it
// afterwards, because the language files take several hundred megabytes of memory.
(() => {
  const IDLE_MS = 120000;
  let worker, idle, next = 0;
  let loaded = new Set();
  const waiting = new Map();

  function stop(reason) {
    worker?.terminate();
    worker = undefined;
    loaded = new Set();
    for (const { reject } of waiting.values()) reject(new Error(reason));
    waiting.clear();
  }

  function start() {
    worker = new Worker(new URL("translator/worker.js", document.baseURI));
    worker.onmessage = ({ data }) => {
      const task = waiting.get(data.id);
      waiting.delete(data.id);
      if (data.error) task?.reject(new Error(data.error));
      else task?.resolve(data.text);
      if (waiting.size === 0) idle = setTimeout(() => stop("idle"), IDLE_MS);
    };
    worker.onerror = () => stop("translator stopped");
  }

  /** Every language has a model to and from English, so others go through it. */
  globalThis.campusConnectTranslate = (text, from, to) => {
    const pairs = from === "en" || to === "en" ? [`${from}-${to}`] : [`${from}-en`, `en-${to}`];
    clearTimeout(idle);
    // Keep at most two models in memory, unless one is still being used.
    if (worker && waiting.size === 0 && new Set([...loaded, ...pairs]).size > 2) stop("changing language");
    if (!worker) start();
    pairs.forEach((pair) => loaded.add(pair));
    return new Promise((resolve, reject) => {
      const id = ++next;
      waiting.set(id, { resolve, reject });
      worker.postMessage({ id, text, pairs });
    });
  };
})();
