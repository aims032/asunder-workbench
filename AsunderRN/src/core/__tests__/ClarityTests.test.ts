import { BenchTuning, clarityFocus, clarityStep, createClarity } from '../index';
import type { ClarityState } from '../index';

// The CLARITY gauge's two bars (Clarity.ts). New, no Swift version.

/** Run the gauge for `seconds`, in small steps, with the stick and the lock held as given. */
function run(state: ClarityState, seconds: number, rawUp: number, locked: boolean): ClarityState {
  const dt = 0.05;
  let next = state;
  for (let t = 0; t < seconds - 1e-9; t += dt) {
    next = clarityStep(next, dt, rawUp, locked);
  }
  return next;
}

describe('the gauge when the app opens', () => {
  test('no clarity, her side full', () => {
    expect(createClarity()).toEqual({ clarity: 0, reserve: 1 });
  });
});

describe('building clarity', () => {
  test('holding up while locked fills it in clarityRiseSeconds', () => {
    const half = run(createClarity(), BenchTuning.clarityRiseSeconds / 2, 1, true);
    expect(half.clarity).toBeCloseTo(0.5, 2);
    const full = run(createClarity(), BenchTuning.clarityRiseSeconds, 1, true);
    expect(full.clarity).toBeCloseTo(1, 2);
  });

  test('holding up with no lock builds nothing', () => {
    expect(run(createClarity(), 3, 1, false).clarity).toBe(0);
  });

  test('a resting stick builds nothing, even locked', () => {
    expect(run(createClarity(), 3, 0, true).clarity).toBe(0);
  });

  test('it never goes past full or below empty', () => {
    expect(run(createClarity(), BenchTuning.clarityRiseSeconds * 2, 1, true).clarity).toBeLessThanOrEqual(1);
    expect(run({ clarity: 0.2, reserve: 1 }, 30, -1, true).clarity).toBe(0);
  });
});

describe('losing clarity', () => {
  const built: ClarityState = { clarity: 1, reserve: 1 };

  test('letting go drains it in clarityFallSeconds', () => {
    expect(run(built, BenchTuning.clarityFallSeconds / 2, 0, true).clarity).toBeCloseTo(0.5, 2);
    expect(run(built, BenchTuning.clarityFallSeconds, 0, true).clarity).toBeCloseTo(0, 2);
  });

  test('losing the lock drains it even with the stick held up', () => {
    expect(run(built, 1, 1, false).clarity).toBeLessThan(1);
  });

  test('pulling down drains it faster than letting go', () => {
    const letGo = run(built, 0.5, 0, true).clarity;
    const pulled = run(built, 0.5, -1, true).clarity;
    expect(pulled).toBeLessThan(letGo);
  });
});

describe('her side', () => {
  test('stays full while there is no clarity', () => {
    expect(run(createClarity(), 10, 0, true).reserve).toBe(1);
  });

  test('drains while clarity is held, faster the more clarity there is', () => {
    const little = clarityStep({ clarity: 0.25, reserve: 1 }, 1, 1, true).reserve;
    const lots = clarityStep({ clarity: 0.9, reserve: 1 }, 1, 1, true).reserve;
    expect(little).toBeLessThan(1);
    expect(lots).toBeLessThan(little);
  });

  test('at full clarity it empties in about costDrainSeconds', () => {
    const after = run({ clarity: 1, reserve: 1 }, BenchTuning.costDrainSeconds / 2, 1, true);
    expect(after.reserve).toBeCloseTo(0.5, 1);
  });

  test('once it is empty, clarity cannot be built and falls back', () => {
    const after = run({ clarity: 0.5, reserve: 0 }, 1, 1, true);
    expect(after.clarity).toBeLessThan(0.5);
    expect(run({ clarity: 0, reserve: 0 }, 0.5, 1, true).clarity).toBe(0);
  });

  test('holding up on an empty bar does not refill it', () => {
    const after = run({ clarity: 0, reserve: 0 }, 5, 1, true);
    expect(after).toEqual({ clarity: 0, reserve: 0 });
  });

  test('refills only once clarity is back at zero', () => {
    expect(clarityStep({ clarity: 0, reserve: 0.5 }, 1, 0, false).reserve).toBeGreaterThan(0.5);
    expect(clarityStep({ clarity: 0.8, reserve: 0.5 }, 0.1, 0, false).reserve).toBeLessThan(0.5);
  });
});

describe('time that makes no sense', () => {
  test('zero, negative or broken time changes nothing', () => {
    const state: ClarityState = { clarity: 0.4, reserve: 0.6 };
    expect(clarityStep(state, 0, 1, true)).toEqual(state);
    expect(clarityStep(state, -1, 1, true)).toEqual(state);
    expect(clarityStep(state, NaN, 1, true)).toEqual(state);
  });
});

describe('clarityFocus', () => {
  test('with no clarity the beam is held back to focusWithoutClarity of the key', () => {
    expect(clarityFocus(0.8, 0)).toBeCloseTo(0.8 * BenchTuning.focusWithoutClarity, 10);
  });

  test('full clarity gives everything the FOCUS key is set to', () => {
    expect(clarityFocus(0.8, 1)).toBeCloseTo(0.8, 10);
  });

  test('more clarity is never blurrier', () => {
    expect(clarityFocus(0.8, 0.6)).toBeGreaterThan(clarityFocus(0.8, 0.3));
  });
});
