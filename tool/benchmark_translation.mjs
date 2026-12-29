// Translates student-style sentences in all 30 directions and writes a Markdown
// sheet for native speakers to score. Usage:
//   node tool/benchmark_translation.mjs http://localhost:5000 [api-key]
import { writeFileSync } from "node:fs";

const [url = "http://localhost:5000", key] = process.argv.slice(2);
const LANGS = ["en", "fr", "ar", "zh-Hans", "es", "pt"];
const SAMPLES = {
  en: ["Does anyone know a good restaurant near campus?", "The deadline got pushed to Friday, don't panic lol"],
  fr: ["Nous cherchons deux joueurs pour le match de samedi.", "J'ai raté le bus, tu peux me garder une place ?"],
  ar: ["هل تبقى المكتبة مفتوحة حتى الساعة 10 مساءً؟", "ضاعت بطاقتي الجامعية أمام المبنى 3، من وجدها؟"],
  "zh-Hans": ["南门的面馆很好吃,就是要排队。", "明天的课取消了,老师说下周补。"],
  es: ["Esta noche hay música en vivo junto al lago.", "¿Me prestas tus apuntes? Falté a clase ayer."],
  pt: ["Alguém deixou uma bicicleta azul em frente ao prédio 3.", "Você quer estudar junto esta semana?"],
};
const rows = ["| From | To | ms | Original | Translation | Score 1-5 |", "|---|---|---|---|---|---|"];
const cell = (s) => String(s).replaceAll("|", "\\|").replaceAll("\n", " ");
let failed = 0;
for (const source of LANGS) for (const target of LANGS) {
  if (source === target) continue;
  for (const q of SAMPLES[source]) {
    const start = performance.now();
    let text;
    try {
      const r = await fetch(`${url}/translate`, {
        method: "POST", headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ q, source, target, format: "text", ...(key && { api_key: key }) }),
        signal: AbortSignal.timeout(30_000),
      });
      const data = await r.json();
      if (!r.ok) throw new Error(data.error ?? r.status);
      text = data.translatedText;
    } catch (e) { text = `FAILED: ${e.message}`; failed++; }
    rows.push(`| ${source} | ${target} | ${Math.round(performance.now() - start)} | ${cell(q)} | ${cell(text)} | |`);
  }
}
writeFileSync("translation_benchmark.md", rows.join("\n") + "\n");
console.log(`${rows.length - 2} translations, ${failed} failed. See translation_benchmark.md`);
process.exitCode = failed ? 1 : 0;
