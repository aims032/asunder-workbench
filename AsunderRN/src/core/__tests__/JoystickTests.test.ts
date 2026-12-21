import { BenchTuning, stickPush, stickTuneSpeed } from '../index';

// What a push of the joystick means (Joystick.ts). New, no Swift version.

describe('stickPush', () => {
  test('the middle, and anything inside the dead zone, is no push at all', () => {
    expect(stickPush(0)).toBe(0);
    expect(stickPush(BenchTuning.stickDeadZone)).toBe(0);
    expect(stickPush(-BenchTuning.stickDeadZone * 0.5)).toBe(0);
  });

  test('all the way over is a full push, either way', () => {
    expect(stickPush(1)).toBeCloseTo(1, 10);
    expect(stickPush(-1)).toBeCloseTo(-1, 10);
  });

  test('past the edge counts as the edge', () => {
    expect(stickPush(5)).toBeCloseTo(1, 10);
    expect(stickPush(-5)).toBeCloseTo(-1, 10);
  });

  test('a harder push is never a weaker one', () => {
    let last = 0;
    for (let raw = 0; raw <= 1.0001; raw += 0.05) {
      const push = stickPush(raw);
      expect(push).toBeGreaterThanOrEqual(last);
      last = push;
    }
  });

  test('left mirrors right', () => {
    expect(stickPush(-0.6)).toBeCloseTo(-stickPush(0.6), 10);
  });

  test('a broken reading is no push', () => {
    expect(stickPush(NaN)).toBe(0);
  });
});

describe('stickTuneSpeed', () => {
  test('a full push right tunes up the band at the speed in BenchTuning', () => {
    expect(stickTuneSpeed(1)).toBeCloseTo(BenchTuning.stickNotchesPerSecond, 10);
    expect(stickTuneSpeed(-1)).toBeCloseTo(-BenchTuning.stickNotchesPerSecond, 10);
  });

  test('a resting stick does not tune', () => {
    expect(stickTuneSpeed(0)).toBe(0);
  });
});
