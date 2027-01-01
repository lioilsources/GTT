// Maps of the cities for the store page (olin.now, docs/galleries.md there): the whole area a car can drive.
// Usage (in web/): npx vite --port 5181, then npx tsx scripts/cityMaps.ts <out dir> <city> [...]
// Draws the packs of public/shared/packs (`citypack pull all`, `metro sync`).
/* eslint-disable @typescript-eslint/no-explicit-any */
import { existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';

import { chromium } from 'playwright';

const C = '../content/cities/';
const [OUT, ...CITIES] = process.argv.slice(2);
mkdirSync(OUT!, { recursive: true });
async function main(): Promise<void> {
const b = await chromium.launch(); const p = await (await b.newContext({ viewport: { width: 1080, height: 1350 } })).newPage();
p.on('pageerror', (e) => console.log('ERR', e.message));
await p.addInitScript('window.__name = (f) => f;');
await p.goto('http://localhost:5181/privacy.html');
for (const c of CITIES) {
  // Sydney still has the map of its centre (plans/M30_TEPNY.md).
  const f = c !== 'sydney' && existsSync(C + c + '/frame.geojson') ? 'frame.geojson' : 'area.geojson';
  const g = JSON.parse(readFileSync(C + c + '/' + f, 'utf8')).features[0].geometry; const polys = g.type === 'MultiPolygon' ? g.coordinates : [g.coordinates];
  const url = await p.evaluate(async ({ c, polys }) => {
    const M = await import('/src/world/model.ts' as any), N = await import('/src/phone/mapNature.ts' as any);
    const ver = (await (await fetch(`/shared/packs/${c}/current.json`)).json()).version;
    const src = { read: async (q: string) => { const r = await fetch(`/shared/packs/${c}/${ver}/${q}`); if (!r.ok) throw new Error(q); return new Uint8Array(await r.arrayBuffer()); } };
    const city = await M.City.load(src); const o = city.manifest, k = Math.PI / 180, R = 6371008.8, cs = Math.cos(o.originLat * k);
    const rings = polys.map((P: any) => P.map((r: any) => r.map(([lo, la]: number[]) => [(lo! - o.originLon) * k * R * cs, (la! - o.originLat) * k * R])));
    const n = new N.MapNatureSource(city, src); await (n as any).loadLods();
    let x0 = 1e9, x1 = -1e9, y0 = 1e9, y1 = -1e9; for (const P of rings) for (const [x, y] of P[0]) { x0 = Math.min(x0, x); x1 = Math.max(x1, x); y0 = Math.min(y0, y); y1 = Math.max(y1, y); }
    const W = 1080, H = 1080, pad = 36, s = Math.min((W - 2 * pad) / (x1 - x0), (H - 2 * pad - 50) / (y1 - y0));
    const X = (x: number) => W / 2 + (x - (x0 + x1) / 2) * s, Y = (y: number) => H / 2 - 25 - (y - (y0 + y1) / 2) * s;
    const cv = document.createElement('canvas'); cv.width = W; cv.height = H; const g = cv.getContext('2d')!;
    g.fillStyle = '#20242c'; g.fillRect(0, 0, W, H);
    const area = new Path2D(); for (const P of rings) for (const r of P) { r.forEach(([x, y]: number[], i: number) => (i ? area.lineTo(X(x!), Y(y!)) : area.moveTo(X(x!), Y(y!)))); area.closePath(); }
    g.save(); g.shadowColor = 'rgba(0,0,0,.45)'; g.shadowBlur = 30; g.shadowOffsetY = 10; g.fillStyle = '#efe6d5'; g.fill(area, 'evenodd'); g.restore();
    g.save(); g.clip(area, 'evenodd');
    const mass = (l: any[], col: string) => { const p = new Path2D(); for (const m of l) { let a = 0; for (const e of m.ends) { for (let i = a; i < e; i++) { const x = X(m.xy[2 * i]), y = Y(m.xy[2 * i + 1]); i === a ? p.moveTo(x, y) : p.lineTo(x, y); } p.closePath(); a = e; } } g.fillStyle = col; g.fill(p, 'evenodd'); };
    mass(n.data.park, '#b5d59a'); mass(n.data.wood, '#8fbf7c');
    const wp = new Path2D(); for (const t of n.data.water) for (let i = 0; i + 5 < t.length; i += 6) { wp.moveTo(X(t[i]), Y(t[i + 1])); wp.lineTo(X(t[i + 2]), Y(t[i + 3])); wp.lineTo(X(t[i + 4]), Y(t[i + 5])); wp.closePath(); }
    g.fillStyle = g.strokeStyle = '#5b9bd8'; g.lineWidth = 0.8; g.fill(wp, 'nonzero'); g.stroke(wp);
    g.lineJoin = g.lineCap = 'round';
    const road = (pick: (e: any) => boolean, col: string, w: number) => { const p = new Path2D(); for (const e of city.graph.edges) { if (!e.kept || !pick(e)) continue; for (let i = 0; i < e.pointCount; i++) { const x = X(e.pts[2 * i]), y = Y(e.pts[2 * i + 1]); i ? p.lineTo(x, y) : p.moveTo(x, y); } } g.strokeStyle = col; g.lineWidth = w; g.stroke(p); };
    road((e) => !e.artery && e.roadClass > 3, '#a79f92', 1); road((e) => !e.artery && e.roadClass <= 3, '#7d766b', 2);
    road((e) => e.artery, '#a8480f', 9); road((e) => e.artery, '#f08a2c', 5.5);
    g.restore(); g.strokeStyle = '#ffffff'; g.lineWidth = 3; g.stroke(area);
    const km = [10, 5, 2, 1].find((v) => v * 1000 * s < 330)!, L = km * 1000 * s; g.fillStyle = g.strokeStyle = '#fff'; g.lineWidth = 5; g.beginPath(); g.moveTo(pad, H - 42); g.lineTo(pad, H - 30); g.lineTo(pad + L, H - 30); g.lineTo(pad + L, H - 42); g.stroke(); g.font = '600 32px system-ui'; g.fillText(`${km} km`, pad + L + 18, H - 22);
    g.font = '400 20px system-ui'; g.fillStyle = '#aab'; g.textAlign = 'right'; g.fillText('© OpenStreetMap, Overture Maps', W - 26, H - 20);
    return cv.toDataURL('image/png');
  }, { c, polys });
  writeFileSync(join(OUT!, `${c}.png`), Buffer.from(url.split(',')[1]!, 'base64')); console.log(c);
}
await b.close();
}

void main();
