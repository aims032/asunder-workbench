// THE CLARITY GAUGE, AS NUMBERS (wireframe, Dec 20).
//
// Two bars on the scope:
//   - CLARITY (left): rises while you hold the joystick UP and the dial is
//     locked on a transmission. The scope's beam sharpens as it rises.
//   - HER SIDE (right): starts full and drains while CLARITY is up. Looking
//     closely costs her something.
// Let go, or lose the lock, and CLARITY drains away. Pull the stick DOWN and
// it drains faster.
//
// WHAT'S STILL OPEN (Evan's to decide; each is a placeholder here):
//   - What happens when her side runs out. For now CLARITY just can't rise
//     any more and falls back.
//   - Whether her side refills. For now it does, slowly, once CLARITY is back
//     at zero and the stick is no longer pushed up
//     (BenchTuning.costRefillSeconds; 0 = never).
//   - Whether any of this is remembered between sessions. For now it isn't.
//
// Plain names on purpose: `clarity` and `reserve` are just two numbers.
// RULE: a helper function has to be written ABOVE the first place it is used.
'worklet';

import { stickPush } from './Joystick';
import { BenchTuning } from './Tuning';

/** Where the two bars are. Both run 0 (empty) to 1 (full). */
export interface ClarityState {
  /** The left bar. */
  clarity: number;
  /** The right bar: what is left on her side. */
  reserve: number;
}

/** The gauge as it is when the app opens: no clarity, her side full. */
export function createClarity(): ClarityState {
  return { clarity: 0, reserve: 1 };
}

/** `x` kept between 0 and 1. */
function unit(x: number): number {
  return x < 0 ? 0 : x > 1 ? 1 : x;
}

/** How much of a bar moves in `dt` seconds when the whole bar takes `seconds`. 0 seconds = never. */
function share(dt: number, seconds: number): number {
  return seconds > 0 ? dt / seconds : 0;
}

/**
 * Move the gauge on by `dt` seconds and give back the new state.
 * `rawUp` is where the stick is up and down: 1 = all the way up, -1 = all
 * the way down. `locked` is whether the dial is locked on a transmission.
 */
export function clarityStep(state: ClarityState, dt: number, rawUp: number, locked: boolean): ClarityState {
  // Skip zero, negative or NaN time.
  if (!(dt > 0)) {
    return state;
  }
  const T = BenchTuning;
  const push = stickPush(rawUp);

  let clarity = state.clarity;
  if (push > 0 && locked && state.reserve > 0) {
    clarity += push * share(dt, T.clarityRiseSeconds);
  } else if (push < 0) {
    clarity -= -push * share(dt, T.clarityPullDownSeconds) + share(dt, T.clarityFallSeconds);
  } else {
    clarity -= share(dt, T.clarityFallSeconds);
  }
  clarity = unit(clarity);

  // Her side drains in step with how much clarity you are holding. It
  // refills only once the clarity is all gone AND you have stopped pushing
  // up. (Without that second part, holding up on an empty bar would refill a
  // sliver and spend it straight away, and the gauge would flicker.)
  let reserve = state.reserve;
  if (clarity > 0) {
    reserve -= clarity * share(dt, T.costDrainSeconds);
  } else if (!(push > 0)) {
    reserve += share(dt, T.costRefillSeconds);
  }
  reserve = unit(reserve);

  return { clarity: clarity, reserve: reserve };
}

/**
 * How sharp the scope's beam is: what the FOCUS key is set to (0 to 1),
 * held back until CLARITY brings it the rest of the way.
 */
export function clarityFocus(keyFocus: number, clarity: number): number {
  const floor = BenchTuning.focusWithoutClarity;
  return keyFocus * (floor + (1 - floor) * unit(clarity));
}
