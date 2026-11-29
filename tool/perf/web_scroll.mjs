// Scrolls the model list of a built web app in headless Chrome and prints
// frame-interval stats. Usage: node web_scroll.mjs <url> <label>
import puppeteer from 'puppeteer';

const [url, label] = process.argv.slice(2);
const browser = await puppeteer.launch({
  headless: true,
  args: ['--no-sandbox', '--enable-unsafe-swiftshader'],
});
const page = await browser.newPage();
await page.setViewport({ width: 400, height: 860, deviceScaleFactor: 2, isMobile: true, hasTouch: false });
const t0 = Date.now();
await page.goto(url, { waitUntil: 'networkidle0', timeout: 120000 });
await page.waitForSelector('flutter-view', { timeout: 120000 });
await new Promise((r) => setTimeout(r, 1500));
const loadMs = Date.now() - t0;
const renderer = await page.evaluate(() => {
  const cfg = window._flutter?.buildConfig?.builds ?? [];
  return JSON.stringify(cfg.map((b) => b.renderer + ':' + b.compileTarget));
});
// Enable semantics and tap «شروع کنیم» to reach the long model list.
await page.evaluate(async () => {
  document.querySelector('flt-semantics-placeholder')?.click();
  await new Promise((r) => setTimeout(r, 800));
  const el = [...document.querySelectorAll('flt-semantics')].find((e) =>
    (e.getAttribute('aria-label') || e.textContent || '').trim().startsWith('شروع کنیم'));
  el?.click();
  await new Promise((r) => setTimeout(r, 1500));
});
await page.mouse.move(200, 500);
const out = await page.evaluate(async () => {
  const frames = [];
  let last = performance.now();
  let run = true;
  const loop = (t) => { frames.push(t - last); last = t; if (run) requestAnimationFrame(loop); };
  requestAnimationFrame(loop);
  window.__stop = () => { run = false; return frames; };
  return true;
});
for (let round = 0; round < 3; round++) {
  for (let i = 0; i < 40; i++) { await page.mouse.wheel({ deltaY: 80 }); await new Promise((r) => setTimeout(r, 16)); }
  for (let i = 0; i < 40; i++) { await page.mouse.wheel({ deltaY: -80 }); await new Promise((r) => setTimeout(r, 16)); }
}
const f = (await page.evaluate(() => window.__stop())).slice(3).sort((a, b) => a - b);
const avg = f.reduce((s, x) => s + x, 0) / f.length;
const pct = (p) => f[Math.min(f.length - 1, Math.floor(f.length * p))].toFixed(1);
console.log(JSON.stringify({ label, renderer, loadMs, frames: f.length, avgMs: avg.toFixed(1), p50: pct(0.5), p90: pct(0.9), p99: pct(0.99), over33ms: f.filter((x) => x > 33.4).length }));
await browser.close();
