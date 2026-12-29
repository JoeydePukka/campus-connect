// Called from Dart. Starts the translation worker when first needed and stops it
// afterwards, because the language files take several hundred megabytes of memory.
(() => {
  const IDLE_MS = 120000;
  const TASK_MS = 600000; // Long enough for a first download on a slow network.
  const MAX_MODELS = 2;
  let worker, idle, fail;
  let loaded = new Set();
  let queue = Promise.resolve();

  /** Ends the worker, which is the only way to give its memory back. */
  function stop(reason) {
    worker?.terminate();
    worker = undefined;
    loaded = new Set();
    fail?.(new Error(reason));
  }

  function run(text, pairs) {
    clearTimeout(idle);
    if (new Set([...loaded, ...pairs]).size > MAX_MODELS) stop("changing language");
    worker ??= new Worker(new URL("translator/worker.js", document.baseURI));
    pairs.forEach((pair) => loaded.add(pair));
    let limit;
    return new Promise((resolve, reject) => {
      fail = reject;
      limit = setTimeout(() => stop("too slow"), TASK_MS);
      worker.onmessage = ({ data }) =>
        data.error ? reject(new Error(data.error)) : resolve(data.text);
      worker.onerror = () => stop("translator stopped");
      worker.postMessage({ text, pairs });
    }).finally(() => {
      clearTimeout(limit);
      fail = undefined;
      idle = setTimeout(() => stop("idle"), IDLE_MS);
    });
  }

  /**
   * Every language has a model to and from English, so others go through it.
   * One request at a time: only then can the memory limit hold however many
   * translations a reader asks for at once.
   */
  globalThis.campusConnectTranslate = (text, from, to) => {
    const pairs = from === "en" || to === "en" ? [`${from}-${to}`] : [`${from}-en`, `en-${to}`];
    const result = queue.then(() => run(text, pairs));
    queue = result.catch(() => {}); // A failure must not block the next one.
    return result;
  };
})();
