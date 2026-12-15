// Headless render: drives project/index.html frame by frame, then encodes with ffmpeg.
import { chromium } from 'playwright';
import { spawnSync } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';

const FPS = Number(process.env.FPS || 30);
const DURATION = Number(process.env.DURATION || 10);
const WIDTH = Number(process.env.WIDTH || 1280);
const HEIGHT = Number(process.env.HEIGHT || 720);
const PAGE = process.env.PAGE || 'project/index.html';
const OUT = process.env.OUT || 'out/render.mp4';

const totalFrames = Math.round(FPS * DURATION);
const framesDir = fs.mkdtempSync('/tmp/frames-');
fs.mkdirSync(path.dirname(OUT), { recursive: true });

console.log(`rendering ${totalFrames} frames at ${WIDTH}x${HEIGHT} ${FPS}fps -> ${OUT}`);

const browser = await chromium.launch({ args: ['--no-sandbox'] });
const page = await browser.newPage({ viewport: { width: WIDTH, height: HEIGHT }, deviceScaleFactor: 1 });
await page.goto('file://' + path.resolve(PAGE));
await page.waitForFunction(() => window.__ready === true, null, { timeout: 30000 });

for (let i = 0; i < totalFrames; i++) {
  await page.evaluate((t) => window.renderFrame(t), i / FPS);
  await page.screenshot({ path: path.join(framesDir, `f${String(i).padStart(5, '0')}.png`) });
  if (i % 30 === 0) console.log(`frame ${i}/${totalFrames}`);
}

await browser.close();

const ff = spawnSync('ffmpeg', [
  '-y',
  '-framerate', String(FPS),
  '-i', path.join(framesDir, 'f%05d.png'),
  '-c:v', 'libx264',
  '-pix_fmt', 'yuv420p',
  '-crf', '20',
  '-movflags', '+faststart',
  OUT,
], { stdio: 'inherit' });

fs.rmSync(framesDir, { recursive: true, force: true });
if (ff.error) {
  console.error('ffmpeg spawn error:', ff.error.message);
}
if (ff.status !== 0) {
  console.error('ffmpeg failed with status', ff.status);
  process.exit(1);
}
console.log('wrote', OUT, fs.statSync(OUT).size, 'bytes');
