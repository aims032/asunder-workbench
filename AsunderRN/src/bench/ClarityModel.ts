import type { SharedValue } from 'react-native-reanimated';

import { BenchTuning, clarityStep, createClarity } from '../core';
import type { ClarityState } from '../core';
import { createStore } from '../desk/Store';
import type { Store } from '../desk/Store';
import type { TuneInStatus } from '../tunein/TuneInWatcher';

// THE LIVE CLARITY GAUGE: works the two bars out a few times a second.
//
// Each time, it reads how far up the joystick is held and whether the dial is
// locked on a transmission, and moves the bars on (the rules are in
// core/Clarity.ts). The gauge on the scope and the scope's own sharpness both
// watch `state`.
//
// It runs on the ordinary JS thread (a timer), like the tune-in watcher,
// because it's slow and steady and nothing here has to land on an exact frame.

export interface ClarityModel {
  state: Store<ClarityState>;
  stop(): void;
}

/** Two bar readings this close together count as the same (no need to redraw). */
const SMALLEST_CHANGE = 0.002;

export function createClarityModel(stickUp: SharedValue<number>, tuneIn: Store<TuneInStatus>): ClarityModel {
  const state = createStore<ClarityState>(createClarity());
  let last = Date.now() / 1000;

  function check() {
    const now = Date.now() / 1000;
    const dt = now - last;
    last = now;
    const before = state.get();
    const locked = tuneIn.get().stage === 'locked';
    const after = clarityStep(before, dt, stickUp.value, locked);
    const moved =
      Math.abs(after.clarity - before.clarity) > SMALLEST_CHANGE ||
      Math.abs(after.reserve - before.reserve) > SMALLEST_CHANGE ||
      // Always land exactly on the ends, so a bar never sticks a hair short.
      (after.clarity !== before.clarity && (after.clarity === 0 || after.clarity === 1)) ||
      (after.reserve !== before.reserve && (after.reserve === 0 || after.reserve === 1));
    if (moved) {
      state.set(after);
    }
  }

  const timer = setInterval(check, 1000 / BenchTuning.clarityChecksPerSecond);
  return {
    state,
    stop: () => clearInterval(timer),
  };
}
