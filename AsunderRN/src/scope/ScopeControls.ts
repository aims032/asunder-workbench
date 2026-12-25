import { hzLabel } from '../analyzer/AnalyzerControls';
import { bandMoved, currentBandDisplay, ScopeTuning, Tuning } from '../core';
import type { BandPosition, ScopeMode, ScopeSettings } from '../core';

// THE SCOPE'S FRONT PANEL, AS NUMBERS: which settings it has, what one step
// of the knob does to each, and how each reads on its key.
// No drawing here, so Evan's artwork for the keys and the knob can replace
// the placeholder pictures without touching any of this.
//
// It works like the analyzer's panel: press a key to pick what the knob
// changes, then turn the knob. MODE flips between the two modes
// (Instruments §5): Time (the waveform at the dial) and X-Y (the dial
// against a second cursor on the band).

/** What the knob is set to change. The first three belong to Time mode, the last three to X-Y; Volts is in both. */
export type ScopeFunction = 'time' | 'volts' | 'trigger' | 'cursor' | 'phase' | 'persist';

export interface ScopePanelState {
  mode: ScopeMode;
  active: ScopeFunction;
  /** Which of ScopeTuning.timeSteps. */
  timeIndex: number;
  /** Which of ScopeTuning.voltSteps. */
  voltsIndex: number;
  /** The trigger level, in grid squares above the middle of the screen. */
  triggerDivisions: number;
  /** Which of ScopeTuning.persistSteps. */
  persistIndex: number;
  /** Where the second cursor sits on the band. */
  cursorB: BandPosition;
  /** The phase, in knob notches (each ScopeTuning.phaseStepDegrees). */
  phaseSteps: number;
}

/**
 * `dialStart` is where the dial opens: the second cursor starts there too,
 * so it isn't parked on anything before the listener has found it.
 */
export function initialScopePanel(dialStart: BandPosition): ScopePanelState {
  const t = ScopeTuning;
  return {
    mode: 'time',
    active: 'time',
    timeIndex: Math.max(0, t.timeSteps.indexOf(t.startTime)),
    voltsIndex: Math.max(0, t.voltSteps.indexOf(t.startVolts)),
    triggerDivisions: t.startTriggerDivisions,
    persistIndex: Math.max(0, t.persistSteps.indexOf(t.startPersist)),
    cursorB: dialStart,
    phaseSteps: 0,
  };
}

export function scopeSecondsPerDivision(panel: ScopePanelState): number {
  return ScopeTuning.timeSteps[panel.timeIndex];
}

export function scopeVoltsPerDivision(panel: ScopePanelState): number {
  return ScopeTuning.voltSteps[panel.voltsIndex];
}

export function scopePhaseDegrees(panel: ScopePanelState): number {
  return panel.phaseSteps * ScopeTuning.phaseStepDegrees;
}

/** What the scope's core needs from the panel. */
export function scopePanelSettings(panel: ScopePanelState): ScopeSettings {
  const volts = scopeVoltsPerDivision(panel);
  return {
    mode: panel.mode,
    secondsPerDivision: scopeSecondsPerDivision(panel),
    // The level is set on the screen, in grid squares, so in volts it
    // follows the gain (as on an analog scope).
    triggerLevel: panel.triggerDivisions * volts,
    triggerHysteresis: ScopeTuning.triggerHysteresisDivisions * volts,
    traceSeconds: ScopeTuning.persistSteps[panel.persistIndex],
    cursorB: panel.cursorB,
    phase: scopePhaseDegrees(panel) / 360,
  };
}

function clampIndex(i: number, length: number): number {
  return Math.max(0, Math.min(length - 1, i));
}

/**
 * One notch of the knob, `direction` +1 (clockwise) or -1. Clockwise zooms
 * in, the way a real scope's knobs do: a quicker timebase, more gain. It
 * also raises the trigger level, moves the second cursor up the band, turns
 * the phase forward and lengthens the persistence.
 */
export function scopeKnobStep(panel: ScopePanelState, direction: number): ScopePanelState {
  const t = ScopeTuning;
  switch (panel.active) {
    case 'time':
      // timeSteps runs quickest first, so "quicker" is a smaller index.
      return { ...panel, timeIndex: clampIndex(panel.timeIndex - direction, t.timeSteps.length) };
    case 'volts':
      // voltSteps runs most zoomed-in first.
      return { ...panel, voltsIndex: clampIndex(panel.voltsIndex - direction, t.voltSteps.length) };
    case 'trigger': {
      const edge = t.divisionsUp / 2; // the top and bottom of the screen
      const level = panel.triggerDivisions + direction * t.triggerStepDivisions;
      return { ...panel, triggerDivisions: Math.max(-edge, Math.min(edge, level)) };
    }
    case 'cursor': {
      // The band is a loop, so the cursor just keeps going round.
      const step = direction * t.cursorStepDetents * Tuning.detentSpacing;
      return { ...panel, cursorB: bandMoved(panel.cursorB, step) };
    }
    case 'phase': {
      const notchesPerTurn = Math.round(360 / t.phaseStepDegrees);
      const steps = (panel.phaseSteps + direction + notchesPerTurn) % notchesPerTurn;
      return { ...panel, phaseSteps: steps };
    }
    case 'persist':
      return { ...panel, persistIndex: clampIndex(panel.persistIndex + direction, t.persistSteps.length) };
  }
}

/** Did that step actually change anything? (No tick at the end of a range.) */
export function scopePanelChanged(a: ScopePanelState, b: ScopePanelState): boolean {
  return (
    a.timeIndex !== b.timeIndex ||
    a.voltsIndex !== b.voltsIndex ||
    a.triggerDivisions !== b.triggerDivisions ||
    a.persistIndex !== b.persistIndex ||
    a.cursorB !== b.cursorB ||
    a.phaseSteps !== b.phaseSteps
  );
}

/**
 * Pressing a key picks what the knob changes. Pressing CH 2 again while
 * it's already picked brings the second cursor to where the dial is now
 * (`dial`): tune to something, press twice to leave the cursor there, then
 * tune away.
 */
export function scopePress(panel: ScopePanelState, key: ScopeFunction, dial: BandPosition): ScopePanelState {
  if (key === 'cursor' && panel.active === 'cursor') {
    return { ...panel, cursorB: dial };
  }
  return { ...panel, active: key };
}

/** The MODE key: flip between Time and X-Y, and hand the knob to that mode's first control. */
export function scopeNextMode(panel: ScopePanelState): ScopePanelState {
  if (panel.mode === 'time') {
    return { ...panel, mode: 'xy', active: panel.active === 'volts' ? 'volts' : 'cursor' };
  }
  return { ...panel, mode: 'time', active: panel.active === 'volts' ? 'volts' : 'time' };
}

// MARK: How things read on the keys

export const SCOPE_MODE_NAMES: Record<ScopeMode, string> = {
  time: 'Time',
  xy: 'X-Y',
};

/** A length of time as a scope writes it: "100 µs", "2 ms". */
export function scopeTimeLabel(seconds: number): string {
  const microseconds = Math.round(seconds * 1_000_000);
  return microseconds < 1000 ? `${microseconds} µs` : `${microseconds / 1000} ms`;
}

/** A level in volts: "50 mV", "1 V", "-250 mV". */
export function scopeVoltsLabel(volts: number): string {
  const millivolts = Math.round(volts * 1000);
  return Math.abs(millivolts) < 1000 ? `${millivolts} mV` : `${millivolts / 1000} V`;
}

/** The trigger level in volts, for the gain it's at. */
export function scopeTriggerLabel(panel: ScopePanelState): string {
  return scopeVoltsLabel(panel.triggerDivisions * scopeVoltsPerDivision(panel));
}

/** Where the second cursor is, as a frequency. */
export function scopeCursorLabel(panel: ScopePanelState): string {
  return hzLabel(currentBandDisplay.frequencyAt(panel.cursorB));
}
