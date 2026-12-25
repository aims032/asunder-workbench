import type { Scope, ScopeSettings } from '../index';
import {
  createClock,
  createScope,
  scopeAdvance,
  scopeFindTrigger,
  scopeTonePhase,
  scopeTraceSamples,
  scopeWindowSamples,
  ScopeTuning,
  Tuning,
  World,
} from '../index';
import { movingMidday, rms } from './AudioTestHelpers';

// The oscilloscope (new in the React Native app; there's no Swift version).
// What matters most: it shows the same signal the speaker plays, a steady
// tone stands still on it, it always draws something, and two tones in a
// simple ratio keep the same relation on every phone.

describe('ScopeTests', () => {
  const clock = createClock();
  const carrier = World.carrierPosition;
  const farAway = carrier + 0.3;
  const rate = ScopeTuning.sampleRate;
  const frame = 1 / 60;

  function timeSettings(secondsPerDivision = 0.001, triggerLevel = 0.1): ScopeSettings {
    return {
      mode: 'time',
      secondsPerDivision: secondsPerDivision,
      triggerLevel: triggerLevel,
      triggerHysteresis: 0.1,
      traceSeconds: 0.02,
      cursorB: carrier,
      phase: 0,
    };
  }

  function xySettings(cursorB: number, phase: number): ScopeSettings {
    return { ...timeSettings(), mode: 'xy', cursorB: cursorB, phase: phase };
  }

  /** Runs a scope for `seconds` of frames at `dial`. Gives back how many pictures it made. */
  function run(scope: Scope, settings: ScopeSettings, dial: number, seconds: number, start = movingMidday): number {
    let pictures = 0;
    for (let t = 0; t < seconds; t += frame) {
      if (scopeAdvance(scope, frame, settings, dial, start + t, clock)) {
        pictures += 1;
      }
    }
    return pictures;
  }

  /** The picture's points, as a plain list. */
  function picture(values: Float32Array, count: number): number[] {
    return Array.from(values.subarray(0, count));
  }

  /** How alike two signals are: 1 = the same shape, 0 = unrelated, -1 = upside down. */
  function correlation(a: number[], b: number[]): number {
    let ab = 0;
    let aa = 0;
    let bb = 0;
    for (let i = 0; i < a.length; i += 1) {
      ab += a[i] * b[i];
      aa += a[i] * a[i];
      bb += b[i] * b[i];
    }
    return ab / Math.sqrt(aa * bb);
  }

  test('a screen-width of time is the timebase times ten squares', () => {
    expect(scopeWindowSamples(0.001, 48_000)).toBe(480);
    expect(scopeWindowSamples(0.0001, 48_000)).toBe(48);
    expect(scopeTraceSamples(0.02, 48_000)).toBe(960);
  });

  test('the trigger is the first climb through the level', () => {
    const wave = new Float32Array([0.5, -0.5, -0.2, 0.1, 0.4, -0.3, 0.2]);
    expect(scopeFindTrigger(wave, 6, 0, 0)).toBe(3);
    expect(scopeFindTrigger(wave, 6, 0.3, 0)).toBe(4);
    expect(scopeFindTrigger(wave, 6, 0.9, 0)).toBe(-1); // never gets that high
    expect(scopeFindTrigger(wave, 2, 0, 0)).toBe(-1); // not within the search
  });

  test('hysteresis ignores a wiggle that has not dipped far enough first', () => {
    // Climbs through 0.1 at slot 2 after only a shallow dip, then again at
    // slot 6 after a deep one.
    const wave = new Float32Array([0.2, 0.05, 0.15, 0.3, -0.2, 0.0, 0.25]);
    expect(scopeFindTrigger(wave, 6, 0.1, 0)).toBe(2);
    expect(scopeFindTrigger(wave, 6, 0.1, 0.2)).toBe(6);
  });

  test('it draws the static, a full screen-width of it', () => {
    const scope = createScope(rate, 1);
    const settings = timeSettings();
    expect(run(scope, settings, farAway, 3)).toBeGreaterThan(20);
    expect(scope.pictureMode).toBe('time');
    expect(scope.count).toBe(480);
    const y = picture(scope.y, scope.count);
    expect(y.every((v) => Number.isFinite(v))).toBe(true);
    expect(rms(y)).toBeGreaterThan(0.01);
  });

  test('a triggered sweep starts on the way up through the trigger level', () => {
    const scope = createScope(rate, 2);
    const settings = timeSettings(0.001, 0.1);
    run(scope, settings, carrier, 3);
    expect(scope.triggered).toBe(true);
    expect(scope.y[0]).toBeGreaterThanOrEqual(0.1);
  });

  test('with the trigger out of reach it still draws (auto)', () => {
    const scope = createScope(rate, 3);
    const settings = timeSettings(0.001, 5);
    expect(run(scope, settings, farAway, 2)).toBeGreaterThan(10);
    expect(scope.triggered).toBe(false);
    expect(scope.count).toBe(480);
  });

  test('on the Carrier the wave stands still from sweep to sweep', () => {
    // Two sweeps, some time apart, both triggered: the hum should land in
    // the same place on the screen each time. Off the Carrier it's only
    // static, which never repeats.
    function twoSweeps(dial: number): number {
      const scope = createScope(rate, 4);
      const settings = timeSettings(0.002, 0.1);
      run(scope, settings, dial, 3);
      const first = picture(scope.y, scope.count);
      run(scope, settings, dial, 0.5, movingMidday + 3);
      return correlation(first, picture(scope.y, scope.count));
    }
    expect(twoSweeps(carrier)).toBeGreaterThan(0.6);
    expect(Math.abs(twoSweeps(farAway))).toBeLessThan(0.3);
  });

  test('the same seed, settings and moments give the same picture', () => {
    const one = createScope(rate, 7);
    const two = createScope(rate, 7);
    const settings = timeSettings();
    run(one, settings, carrier, 2);
    run(two, settings, carrier, 2);
    expect(picture(one.y, one.count)).toEqual(picture(two.y, two.count));
  });

  test('a slow timebase takes several frames per sweep, and never too much work in one', () => {
    const scope = createScope(rate, 8);
    const settings = timeSettings(0.005);
    const pictures = run(scope, settings, farAway, 2);
    expect(scope.count).toBe(2400);
    // 4,800 samples a sweep at 24,000 a second: about five sweeps a second.
    expect(pictures).toBeGreaterThanOrEqual(8);
    expect(pictures).toBeLessThanOrEqual(11);
  });

  test('changing the timebase starts a fresh sweep of the new length', () => {
    const scope = createScope(rate, 9);
    run(scope, timeSettings(0.005), farAway, 1);
    run(scope, timeSettings(0.0005), farAway, 1);
    expect(scope.count).toBe(240);
  });

  test('a bad dial position is ignored, not drawn', () => {
    const scope = createScope(rate, 10);
    const settings = timeSettings();
    run(scope, settings, farAway, 1);
    expect(scopeAdvance(scope, frame, settings, NaN, movingMidday, clock)).toBe(false);
    run(scope, settings, farAway, 1, movingMidday + 2);
    expect(picture(scope.y, scope.count).every((v) => Number.isFinite(v))).toBe(true);
  });

  test('X-Y: both cursors on the Carrier draw a line; a quarter turn of phase opens it', () => {
    const inStep = createScope(rate, 11);
    run(inStep, xySettings(carrier, 0), carrier, 3);
    expect(inStep.pictureMode).toBe('xy');
    expect(inStep.count).toBe(960);
    const lined = correlation(picture(inStep.x, inStep.count), picture(inStep.y, inStep.count));
    expect(lined).toBeGreaterThan(0.8);

    const quarter = createScope(rate, 11);
    run(quarter, xySettings(carrier, 0.25), carrier, 3);
    const opened = correlation(picture(quarter.x, quarter.count), picture(quarter.y, quarter.count));
    expect(Math.abs(opened)).toBeLessThan(0.3);
  });

  test('X-Y: the bandwidth limit takes hiss off and keeps the hum', () => {
    // Off the Carrier it's all hiss, which the limit mostly removes; on it,
    // the hum is well under the limit and comes through.
    const hiss = createScope(rate, 14);
    run(hiss, xySettings(farAway, 0), farAway, 3);
    const hum = createScope(rate, 14);
    run(hum, xySettings(carrier, 0), carrier, 3);
    expect(rms(picture(hum.x, hum.count))).toBeGreaterThan(1.5 * rms(picture(hiss.x, hiss.count)));
  });

  test('X-Y: static against static is a smear (unrelated)', () => {
    // What's left of the hiss after the bandwidth limit moves slowly, so one
    // short sweep can lean either way by chance. Eight sweeps from eight
    // different seeds, taken together, should lean nowhere.
    const xs: number[] = [];
    const ys: number[] = [];
    for (let seed = 20; seed < 28; seed += 1) {
      const scope = createScope(rate, seed);
      run(scope, xySettings(farAway + 0.1, 0), farAway, 2);
      xs.push(...picture(scope.x, scope.count));
      ys.push(...picture(scope.y, scope.count));
    }
    expect(Math.abs(correlation(xs, ys))).toBeLessThan(0.2);
  });

  test('two tones in an exact ratio keep the same relation at any moment', () => {
    // A 2:3 pair. Where the second tone is when the first starts a cycle
    // must not depend on when you look, or the figure would drift.
    const low = 2 * 110;
    const high = 3 * 110;
    function relation(now: number): number {
      const a = scopeTonePhase(low, now, 0);
      const b = scopeTonePhase(high, now, 0.25);
      // 3 cycles of the low tone take as long as 2 of the high one.
      const r = 2 * b - 3 * a;
      return r - Math.floor(r);
    }
    const first = relation(movingMidday);
    for (const later of [0.37, 12.5, 3600.123, 86_400 * 3 + 0.9]) {
      const again = relation(movingMidday + later);
      const gap = Math.abs(again - first);
      expect(Math.min(gap, 1 - gap)).toBeLessThan(1e-3);
    }
  });

  test('the whistle one detent off shows as the right number of cycles', () => {
    // Count the wave's cycles across the screen: about pitch x time.
    const scope = createScope(rate, 13);
    const settings = timeSettings(0.002, 0);
    const dial = carrier + Tuning.detentSpacing;
    run(scope, settings, dial, 3);
    const y = picture(scope.y, scope.count);
    // Smooth the hiss out first (a short running average), then count.
    const smooth: number[] = [];
    for (let i = 8; i < y.length; i += 1) {
      let sum = 0;
      for (let k = 0; k < 8; k += 1) {
        sum += y[i - k];
      }
      smooth.push(sum / 8);
    }
    // Count full swings: down past -0.05, then up past +0.05.
    let climbs = 0;
    let armed = false;
    for (let i = 0; i < smooth.length; i += 1) {
      if (smooth[i] <= -0.05) {
        armed = true;
      } else if (armed && smooth[i] >= 0.05) {
        climbs += 1;
        armed = false;
      }
    }
    const expected = (Tuning.humHz + Tuning.whistleHzPerDetent) * 0.02;
    expect(climbs).toBeGreaterThan(expected * 0.7);
    expect(climbs).toBeLessThan(expected * 1.4);
  });
});
