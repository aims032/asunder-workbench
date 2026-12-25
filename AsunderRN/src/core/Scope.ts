// The oscilloscope: the shape of the signal, where the analyzer shows where
// its energy sits (Instruments §5, Proposed). Runs on the screen thread
// (see src/scope/ScopeModel.ts).
//
// The `'worklet';` line below marks every function in this file as safe to copy
// over to another thread, which runs its own separate copy of the code.
// It has to stay the first statement in the file.
//
// RULE: a helper function (or constant) has to be written ABOVE the first place
// it is used. Put it below and the code still works on a computer, but it
// breaks on the phone. (One test, DeclarationOrder, checks the order for you.)
'worklet';

// HOW IT GETS ITS SIGNAL
//
// The scope has its own copy of the receiver's signal chain (ReceiverChain:
// static + Carrier through the EQ path), aimed at the same dial position and
// the same clock as the one feeding the speaker. So it draws what you are
// hearing: the same static color, the same whistle at the same pitch, the
// same day-turn dropout. Only the individual grains of hiss differ, and those
// aren't meant to match anything (they differ between phones too).
//
// Why a copy, and not a wire from the speaker: the sound is made on the audio
// thread, which must never be kept waiting, and it shares only two numbers
// with the rest of the app. Sending it whole waveforms would break that rule.
// It's the same choice the analyzer made (Instruments, decision 23).
//
// TWO MODES (Instruments §5):
//   - Time: the waveform at the dial. Time runs across, level goes up.
//   - X-Y:  two places on the band against each other. The dial moves the dot
//           sideways, a second cursor moves it up and down. Two steady tones
//           in a simple ratio close into a figure; anything else smears.
//
// It works in "sweeps", like a real scope: collect a stretch of signal, then
// show it all at once. A slow timebase needs more signal per sweep than one
// frame's share of work, so collecting can take several frames.

import type { AsunderClock } from './AsunderClock';
import type { BandPosition } from './BandModel';
import type { ReceiverChain } from './ReceiverChain';
import { chainRender, createReceiverChain } from './ReceiverChain';
import type { ReceiverTargets } from './Reception';
import { createReceiverTargets, receptionTargets } from './Reception';
import { ScopeTuning } from './Tuning';

/** What the scope draws: a waveform against time, or one signal against another. */
export type ScopeMode = 'time' | 'xy';

/** Where the front panel's controls are set. */
export interface ScopeSettings {
  mode: ScopeMode;
  /** Time mode: the timebase, in seconds per grid square. */
  secondsPerDivision: number;
  /** Time mode: the level the trace locks to, in volts (see Tuning.ts for "volts"). */
  triggerLevel: number;
  /** Time mode: how far below the level the signal must dip before it can trigger, in volts. */
  triggerHysteresis: number;
  /** X-Y mode: how much of the recent past is on screen, in seconds. */
  traceSeconds: number;
  /** X-Y mode: where the second cursor sits on the band. (The first is the dial.) */
  cursorB: BandPosition;
  /** X-Y mode: how far the second tone is turned against the first, in turns (0.25 = 90 degrees). */
  phase: number;
}

/** How many samples one screen-width of time is. */
export function scopeWindowSamples(secondsPerDivision: number, sampleRate: number): number {
  return Math.max(2, Math.round(secondsPerDivision * ScopeTuning.divisionsAcross * sampleRate));
}

/** How many samples an X-Y trace holds. */
export function scopeTraceSamples(traceSeconds: number, sampleRate: number): number {
  return Math.max(2, Math.round(traceSeconds * sampleRate));
}

/**
 * X-Y mode's bandwidth limit, as a number of samples to average over (see
 * ScopeTuning.xyBandwidthHz). 1 = no limit.
 */
export function scopeSmoothingSamples(sampleRate: number): number {
  const hz = ScopeTuning.xyBandwidthHz;
  if (!(hz > 0)) {
    return 1;
  }
  return Math.max(1, Math.round(sampleRate / hz));
}

/** The most samples any setting can put on screen (sets how big the scope's memory is). */
function scopeMostSamples(sampleRate: number): number {
  let most = 2;
  const times = ScopeTuning.timeSteps;
  for (let i = 0; i < times.length; i += 1) {
    most = Math.max(most, scopeWindowSamples(times[i], sampleRate));
  }
  const persists = ScopeTuning.persistSteps;
  for (let i = 0; i < persists.length; i += 1) {
    most = Math.max(most, scopeTraceSamples(persists[i], sampleRate));
  }
  return most;
}

/**
 * Where in its cycle (0 up to 1) a steady tone of `pitch` Hz is at the moment
 * `nowSeconds`, turned by `turns`. Worked out from the shared clock, so two
 * tones keep the same relation to each other on every phone, and a pair in an
 * exact ratio (2:3, say) draws a figure that holds still.
 */
export function scopeTonePhase(pitch: number, nowSeconds: number, turns: number): number {
  const cycles = pitch * nowSeconds + turns;
  return cycles - Math.floor(cycles);
}

/**
 * The trigger: the first place in `samples` (looking from slot 1 up to and
 * including `searchEnd`) where the signal climbs through `level`. A scope
 * starts each sweep there, which is what makes a repeating wave stand still.
 * Gives back -1 if it never does.
 *
 * `hysteresis` keeps hiss from setting it off: the signal must first have
 * been at least that far BELOW the level, and only then does climbing
 * through the level count. With 0, any tiny wiggle across the level counts.
 */
export function scopeFindTrigger(
  samples: Float32Array,
  searchEnd: number,
  level: number,
  hysteresis: number,
): number {
  const armBelow = level - hysteresis;
  let armed = samples[0] <= armBelow;
  for (let i = 1; i <= searchEnd; i += 1) {
    const sample = samples[i];
    if (armed && sample >= level && samples[i - 1] < level) {
      return i;
    }
    if (sample <= armBelow) {
      armed = true;
    }
  }
  return -1;
}

/**
 * The scope's memory. Make one and keep it (ScopeModel.ts does).
 * Everything is internal except the picture at the bottom.
 */
export interface Scope {
  sampleRate: number;

  // Internal. Two copies of the receiver: `a` listens at the dial, `b` at the
  // second cursor (X-Y mode only), each with its own targets.
  a: ReceiverChain;
  b: ReceiverChain;
  targetsA: ReceiverTargets;
  targetsB: ReceiverTargets;
  /** Internal. Working space for one frame's worth of signal. */
  block: Float32Array;

  // Internal. The sweep being collected.
  captureA: Float32Array;
  captureB: Float32Array;
  /** Internal. The mode and length (in samples) this sweep was started with. */
  captureMode: ScopeMode;
  captureSamples: number;
  /** Internal. How many samples of it are in so far. -1 = no sweep started yet. */
  filled: number;
  /** Internal. Samples still to throw away before collecting (X-Y mode, see settleSamples). */
  settling: number;

  // THE PICTURE: the last finished sweep. The drawing reads these.
  /** Time mode: unused. X-Y mode: how far across each point is, in volts. */
  x: Float32Array;
  /** How far up each point is, in volts. */
  y: Float32Array;
  /** How many points of `x` and `y` are in use. 0 = nothing to draw yet. */
  count: number;
  /** Which mode the picture was made in. */
  pictureMode: ScopeMode;
  /** Time mode: true if the sweep found its trigger, false if it gave up and drew anyway. */
  triggered: boolean;
}

/**
 * `seed` picks the two noise sequences (a whole number from 0 up to 2^53 - 1).
 * The chains start silent and fade up like the radio does (Tuning.powerOnFade),
 * so the trace swells in when the app opens, like a tube warming up.
 */
export function createScope(sampleRate: number, seed: number): Scope {
  const most = scopeMostSamples(sampleRate);
  return {
    sampleRate: sampleRate,
    a: createReceiverChain(sampleRate, seed),
    b: createReceiverChain(sampleRate, seed + 1),
    targetsA: createReceiverTargets(),
    targetsB: createReceiverTargets(),
    block: new Float32Array(ScopeTuning.maxSamplesPerFrame),
    // Time mode collects two screen-widths: one to look for the trigger in,
    // and one to draw from wherever it was found.
    // X-Y mode collects the trace plus the bandwidth limit's run-in.
    captureA: new Float32Array(2 * most + scopeSmoothingSamples(sampleRate)),
    captureB: new Float32Array(2 * most + scopeSmoothingSamples(sampleRate)),
    captureMode: 'time',
    captureSamples: 0,
    filled: -1,
    settling: 0,
    x: new Float32Array(most),
    y: new Float32Array(most),
    count: 0,
    pictureMode: 'time',
    triggered: false,
  };
}

/** How many samples a sweep at these settings collects. */
function scopeSweepSamples(settings: ScopeSettings, sampleRate: number): number {
  if (settings.mode === 'xy') {
    // The trace, plus the run-in the bandwidth limit needs before its first point.
    return scopeTraceSamples(settings.traceSeconds, sampleRate) + scopeSmoothingSamples(sampleRate) - 1;
  }
  return 2 * scopeWindowSamples(settings.secondsPerDivision, sampleRate);
}

/** Start collecting a new sweep. (The targets must already be up to date.) */
function scopeBegin(scope: Scope, settings: ScopeSettings, nowSeconds: number): void {
  scope.captureMode = settings.mode;
  scope.captureSamples = scopeSweepSamples(settings, scope.sampleRate);
  scope.filled = 0;
  scope.settling = 0;
  if (settings.mode === 'xy') {
    // Line both tones up with the shared clock (see scopeTonePhase), then
    // let the filters settle from the jolt before collecting.
    scope.a.carrier.phase = scopeTonePhase(scope.targetsA.carrierPitch, nowSeconds, 0);
    scope.b.carrier.phase = scopeTonePhase(scope.targetsB.carrierPitch, nowSeconds, settings.phase);
    scope.settling = ScopeTuning.settleSamples;
  }
}

/** Turn the finished sweep into the picture. */
function scopePublish(scope: Scope, settings: ScopeSettings): void {
  const y = scope.y;
  scope.pictureMode = scope.captureMode;
  if (scope.captureMode === 'xy') {
    // The bandwidth limit: each point is the average of the last `smooth`
    // samples, the same for both signals, which takes most of the hiss off
    // and leaves the tones. (A running total: add the newest sample, drop
    // the one that has just left the average.)
    const smooth = scopeSmoothingSamples(scope.sampleRate);
    const a = scope.captureA;
    const b = scope.captureB;
    const x = scope.x;
    let sumA = 0;
    let sumB = 0;
    for (let i = 0; i < scope.captureSamples; i += 1) {
      sumA += a[i];
      sumB += b[i];
      if (i >= smooth) {
        sumA -= a[i - smooth];
        sumB -= b[i - smooth];
      }
      if (i >= smooth - 1) {
        x[i - smooth + 1] = sumA / smooth;
        y[i - smooth + 1] = sumB / smooth;
      }
    }
    scope.count = scope.captureSamples - smooth + 1;
    scope.triggered = false;
    return;
  }

  // Time mode: start the picture where the signal climbs through the trigger
  // level. If it never does, draw from the start anyway (a real scope's
  // "auto" trigger), so there's always a trace.
  const window = scope.captureSamples / 2;
  let start = scopeFindTrigger(
    scope.captureA,
    window,
    settings.triggerLevel,
    settings.triggerHysteresis,
  );
  scope.triggered = start >= 0;
  if (start < 0) {
    start = 0;
  }
  for (let i = 0; i < window; i += 1) {
    y[i] = scope.captureA[start + i];
  }
  scope.count = window;
}

/**
 * Move the scope on by `dt` seconds: work out this frame's share of signal
 * for the dial position `dial` at the moment `nowSeconds`, and add it to the
 * sweep being collected. Gives back true when a sweep finished, which means
 * the picture (scope.x, scope.y, scope.count) is new.
 *
 * Call it once per screen frame. It creates nothing new in memory.
 */
export function scopeAdvance(
  scope: Scope,
  dt: number,
  settings: ScopeSettings,
  dial: number,
  nowSeconds: number,
  clock: AsunderClock,
): boolean {
  // A bad number (NaN) in the dial or the clock would get stuck in the
  // filters and blank the trace for good, so a frame with one is skipped.
  // (`x - x === 0` is false for NaN and for infinity.)
  if (!(dial - dial === 0) || !(nowSeconds - nowSeconds === 0)) {
    return false;
  }
  const xy = settings.mode === 'xy';

  // Where each copy of the receiver should be: the same sums the sound uses.
  receptionTargets(scope.targetsA, dial, nowSeconds, clock);
  if (xy) {
    receptionTargets(scope.targetsB, settings.cursorB, nowSeconds, clock);
  }

  // A control changed the sweep's mode or length (or this is the first frame): start over.
  if (
    scope.filled < 0 ||
    scope.captureMode !== settings.mode ||
    scope.captureSamples !== scopeSweepSamples(settings, scope.sampleRate)
  ) {
    scopeBegin(scope, settings, nowSeconds);
  }

  // This frame's share of work, in samples. X-Y runs two receivers, so each gets half.
  let budget = Math.min(ScopeTuning.maxSamplesPerFrame, Math.round(dt * ScopeTuning.samplesPerSecond));
  if (xy) {
    budget = Math.floor(budget / 2);
  }
  const block = scope.block;

  while (budget > 0) {
    if (scope.settling > 0) {
      // Run the signal without keeping it.
      const n = Math.min(scope.settling, budget, block.length);
      chainRender(scope.a, block, n, scope.targetsA);
      chainRender(scope.b, block, n, scope.targetsB);
      scope.settling -= n;
      budget -= n;
      continue;
    }

    const n = Math.min(scope.captureSamples - scope.filled, budget, block.length);
    const at = scope.filled;
    chainRender(scope.a, block, n, scope.targetsA);
    for (let i = 0; i < n; i += 1) {
      scope.captureA[at + i] = block[i];
    }
    if (xy) {
      chainRender(scope.b, block, n, scope.targetsB);
      for (let i = 0; i < n; i += 1) {
        scope.captureB[at + i] = block[i];
      }
    }
    scope.filled += n;
    budget -= n;

    if (scope.filled >= scope.captureSamples) {
      scopePublish(scope, settings);
      scopeBegin(scope, settings, nowSeconds);
      // One new picture per frame is plenty; the rest of the budget is left unspent.
      return true;
    }
  }
  return false;
}
