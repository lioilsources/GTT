// Demo shot recorder (specs/bench.md v3 "Demo záběr", Prompts/05 L-S9).
// Usage: npm run build && npm run demo [-- --url http://localhost:4173/] [-- --runs 2] [-- --no-og]
// Records ?demo=roadster in headless Chromium frame by frame on the portrait 1080 × 1920 video to
// run/media/demo_roadster.webm (not in git) and the landscape 1200 × 630 still at the middle of the hop
// to web/public/og.png. With --runs 2 it records twice and fails when the car is not at the same place
// in demo second 10. Starts vite preview itself when --url is not given. Encodes with ffmpeg on PATH or
// the one Playwright installs.
import { spawn, spawnSync, type ChildProcess } from 'node:child_process';
import { existsSync, mkdirSync, readdirSync, readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

import { chromium, type Browser, type Page } from 'playwright';

import { Tuning } from '../src/gen/tuning';

const webDir = join(dirname(fileURLToPath(import.meta.url)), '..');
const mediaDir = join(webDir, '..', 'run', 'media');
const tuning = Tuning.fromJson(JSON.parse(readFileSync(join(webDir, 'public/shared/content/tuning.json'), 'utf8')));
const demo = tuning.demo;

const arg = (name: string): string | undefined => {
  const i = process.argv.indexOf(name);
  return i > 0 ? process.argv[i + 1] : undefined;
};
const runs = Math.max(1, Number(arg('--runs') ?? '1'));
const withOg = !process.argv.includes('--no-og');

interface DemoState {
  t: number;
  phase: string;
  hopAt: number;
  landAt: number;
  doneAt: number;
  x: number;
  y: number;
  track: { x: number; y: number }[];
  running: boolean;
  firstFrameMs: number;
}

async function startPreview(): Promise<{ url: string; proc: ChildProcess }> {
  const port = 4173 + Math.floor(Math.random() * 500);
  const proc = spawn('npx', ['vite', 'preview', '--port', String(port), '--strictPort'], { cwd: webDir, stdio: 'pipe' });
  const url = `http://localhost:${port}/`;
  for (let i = 0; i < 120; i++) {
    try {
      if ((await fetch(url)).ok) return { url, proc };
    } catch {
      // not up yet
    }
    await new Promise((r) => setTimeout(r, 500));
  }
  proc.kill();
  throw new Error('vite preview did not start');
}

const state = (page: Page): Promise<DemoState> =>
  page.evaluate(() => (window as unknown as { metroDemo: { state(): DemoState } }).metroDemo.state());

/** Waits for the demo page's first world frame. */
async function ready(page: Page): Promise<void> {
  await page.waitForFunction(() => {
    const m = (window as unknown as { metroDemo?: { state(): { firstFrameMs: number } } }).metroDemo;
    return !!m && m.state().firstFrameMs > 0;
  }, undefined, { timeout: 60000 });
}

/** Waits until the demo world stops stepping (end of the shot, or the og hold). */
async function finished(page: Page): Promise<DemoState> {
  await page.waitForFunction(() => {
    const m = (window as unknown as { metroDemo: { state(): { running: boolean; t: number } } }).metroDemo;
    return m.state().t > 0 && !m.state().running;
  }, undefined, { timeout: (demo.durationS * 20 + 60) * 1000, polling: 100 });
  return state(page);
}

/** ffmpeg on PATH, else the one Playwright downloads for its own videos (it reads JPEGs and writes VP8). */
function ffmpegPath(): string {
  if (spawnSync('ffmpeg', ['-version']).status === 0) return 'ffmpeg';
  const cache = join(dirname(chromium.executablePath()), '..', '..');
  for (const d of readdirSync(cache).filter((x) => x.startsWith('ffmpeg-'))) {
    for (const f of ['ffmpeg-mac', 'ffmpeg-linux', 'ffmpeg-win64.exe']) if (existsSync(join(cache, d, f))) return join(cache, d, f);
  }
  throw new Error('no ffmpeg: install it or run npx playwright install ffmpeg');
}

/**
 * One portrait recording, frame by frame (?frames): every video frame steps the world by
 * drive.step_hz / video_fps fixed steps, then a JPEG of the page goes to ffmpeg. The video has the
 * demo's own time however slow the machine is.
 */
async function record(browser: Browser, base: string, n: number): Promise<DemoState> {
  // 360 × 640 CSS px at DPR 3 = 1080 × 1920, the layout of a phone.
  const ctx = await browser.newContext({
    viewport: { width: demo.videoW / 3, height: demo.videoH / 3 },
    deviceScaleFactor: 3,
    isMobile: true,
    hasTouch: true,
    locale: 'cs-CZ',
  });
  const page = await ctx.newPage();
  const errors: string[] = [];
  page.on('pageerror', (e) => errors.push(e.message));
  await page.goto(`${base}?demo=roadster&frames`, { waitUntil: 'load' });
  await ready(page);
  const out = join(mediaDir, runs > 1 ? `demo_roadster_${n}.webm` : 'demo_roadster.webm');
  const ff = spawn(ffmpegPath(), ['-y', '-loglevel', 'error', '-f', 'image2pipe', '-framerate', String(demo.videoFps), '-c:v', 'mjpeg', '-i', '-',
    '-c:v', 'vp8', '-b:v', '8M', '-qmin', '0', '-qmax', '40', '-pix_fmt', 'yuv420p', '-an', out], { stdio: ['pipe', 'inherit', 'inherit'] });
  const closed = new Promise<number | null>((r) => ff.on('close', r));
  const steps = Math.max(1, Math.round(tuning.drive.stepHz / demo.videoFps));
  const frames = Math.round(demo.durationS * demo.videoFps);
  for (let i = 0; i < frames; i++) {
    const jpg = await page.screenshot({ type: 'jpeg', quality: 92 });
    if (!ff.stdin.write(jpg)) await new Promise((r) => ff.stdin.once('drain', r));
    await page.evaluate((k) => (window as unknown as { metroDemo: { advance(n: number): Promise<void> } }).metroDemo.advance(k), steps);
    if (i % (demo.videoFps * 5) === 0) process.stdout.write(`  frame ${i} / ${frames}\n`);
  }
  ff.stdin.end();
  const code = await closed;
  const s = await state(page);
  await ctx.close();
  if (errors.length) throw new Error(`page errors: ${errors.join('; ')}`);
  if (code !== 0) throw new Error(`ffmpeg exit ${code}`);
  console.log(`video ${out} (${frames} frames, ${demo.videoFps} fps)`);
  return s;
}

/** The landscape still at the og moment to web/public/og.png. */
async function still(browser: Browser, base: string): Promise<void> {
  const ctx = await browser.newContext({ viewport: { width: demo.ogW, height: demo.ogH }, deviceScaleFactor: 1, locale: 'cs-CZ' });
  const page = await ctx.newPage();
  await page.goto(`${base}?demo=roadster`, { waitUntil: 'load' });
  await ready(page);
  await page.evaluate(() => (window as unknown as { metroDemo: { holdForOg(): void } }).metroDemo.holdForOg());
  const s = await finished(page);
  await page.waitForTimeout(500); // the held frame is drawn again
  const out = join(webDir, 'public', 'og.png');
  await page.screenshot({ path: out });
  await ctx.close();
  console.log(`og ${out} at demo ${s.t.toFixed(2)} s (${s.phase})`);
}

async function main(): Promise<void> {
  mkdirSync(mediaDir, { recursive: true });
  const preview = arg('--url') ? null : await startPreview();
  const base = arg('--url') ?? preview!.url;
  // A GPU on macOS (Metal), SwiftShader elsewhere: the world steps per frame, so a slow GPU only slows the video down.
  const gl = process.platform === 'darwin' ? ['--use-angle=metal', '--ignore-gpu-blocklist'] : ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'];
  const browser = await chromium.launch({ args: gl });
  try {
    const results: DemoState[] = [];
    for (let n = 1; n <= runs; n++) {
      const s = await record(browser, base, n);
      results.push(s);
      const at10 = s.track[9];
      console.log(JSON.stringify({ run: n, t: round(s.t), hopAt: round(s.hopAt), landAt: round(s.landAt), doneAt: round(s.doneAt), at10 }));
    }
    if (runs > 1) {
      const a = results[0]!.track[9], diff = results.slice(1).find((r) => JSON.stringify(r.track[9]) !== JSON.stringify(a));
      if (!a || diff) throw new Error(`second 10 differs: ${JSON.stringify(a)} vs ${JSON.stringify(diff?.track[9])}`);
      console.log(`second 10 identical in ${runs} runs`);
    }
    if (withOg) await still(browser, base);
  } finally {
    await browser.close();
    preview?.proc.kill();
  }
}

const round = (v: number): number => Math.round(v * 100) / 100;

main().then(
  () => process.exit(0), // the vite preview child keeps the event loop alive otherwise
  (e: unknown) => {
    console.error(e);
    process.exit(1);
  },
);
