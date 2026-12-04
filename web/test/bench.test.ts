import { describe, expect, it } from 'vitest';

import { benchResult, frameStats } from '../src/drive/autopilot';

/** specs/bench.md "Měření": frame statistics and the result of a run. */
describe('benchmark measurement (specs/bench.md)', () => {
  it('fps_avg = frames / time, p50 and p99 from sorted frame times, fps_1low = 1000 / p99', () => {
    const ms = [...Array<number>(98).fill(10), 20, 40];
    const st = frameStats(ms);
    expect(st.fpsAvg).toBeCloseTo((100 * 1000) / (98 * 10 + 60), 9);
    expect(st.p50).toBe(10);
    expect(st.p99).toBe(40);
    expect(st.fps1Low).toBe(25);
    expect(frameStats([])).toEqual({ fpsAvg: 0, p50: 0, p99: 0, fps1Low: 0 });
  });
  it('the result names the driven route and leaves memory out when the browser has none', () => {
    const base = {
      device: 'ua', renderer: 'WebGL2', durationS: 61.234, frameMs: [16, 17, 16, 18], firstFrameMs: 812.6,
      heapBytes: null, respawns: 1, date: '2026-12-04T00:00:00.000Z',
    };
    const r = benchResult({ ...base, route: 'prague-petrin' });
    expect(r.route).toBe('prague-petrin');
    expect(r.client).toBe('web');
    expect(r.completed).toBe(true);
    expect(r.duration_s).toBe(61.2);
    expect(r.frames).toBe(4);
    expect(r.first_frame_ms).toBe(813);
    expect(r.frame_ms_p99).toBe(18);
    expect(r.fps_1low).toBe(55.6);
    expect(r.respawns).toBe(1);
    expect('memory_mb' in r).toBe(false);
    expect(benchResult({ ...base, route: 'midtown-42nd', heapBytes: 123_456_789 }).memory_mb).toBe(123);
  });
});
