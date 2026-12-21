// THE JOYSTICK, AS NUMBERS: what a push of the stick means.
//
// One joystick took the place of the two round knobs (wireframe, Dec 20).
//   - Left/right fine-tunes the dial: the big wheel gets you close, the
//     stick lands you exactly on a transmission.
//   - Up/down builds CLARITY (see Clarity.ts).
// No drawing here, so Evan's artwork for the stick can replace the
// placeholder picture without touching any of this. The feel numbers are in
// BenchTuning.
//
// RULE: a helper function has to be written ABOVE the first place it is used
// (the DeclarationOrder test checks this).
'worklet';

import { BenchTuning } from './Tuning';

/**
 * How hard the stick is pushed along one direction, after the dead zone and
 * the curve. `raw` is where the stick is, -1 (all the way one way) to 1 (all
 * the way the other), 0 in the middle. Gives back -1 to 1.
 */
export function stickPush(raw: number): number {
  const T = BenchTuning;
  // (!(x > 0) also catches NaN: a broken reading counts as "not pushed".)
  const size = Math.min(1, Math.abs(raw));
  if (!(size > T.stickDeadZone)) {
    return 0;
  }
  const pastDeadZone = (size - T.stickDeadZone) / (1 - T.stickDeadZone);
  const curved = Math.pow(pastDeadZone, T.stickCurve);
  return raw < 0 ? -curved : curved;
}

/**
 * How fast a sideways push tunes the dial, in notches per second.
 * Right is up the band, left is down.
 */
export function stickTuneSpeed(rawAcross: number): number {
  return stickPush(rawAcross) * BenchTuning.stickNotchesPerSecond;
}
