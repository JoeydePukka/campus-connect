# On-device translation

- `bergamot.js`, `bergamot.wasm`: Mozilla's Bergamot translator 4.0, unmodified, as used by Firefox. Mozilla Public License 2.0, <https://github.com/mozilla/translations>.
- `worker.js`, `translator.js`: ours. They download the language files, check them and run the engine.

Language files are Mozilla's Firefox Translations models (MPL 2.0), downloaded from the npm packages `@langle/mt-*`. See `docs/TRANSLATION.md`.
