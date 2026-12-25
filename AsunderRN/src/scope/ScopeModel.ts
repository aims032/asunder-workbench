import { makeMutable } from 'react-native-reanimated';
import type { SharedValue } from 'react-native-reanimated';

import { createClock, createScope, scopeAdvance, ScopeTuning } from '../core';
import type { AsunderClock, BandPosition, Scope, ScopeSettings } from '../core';

// THE LIVE SCOPE: owns the scope's memory and moves it on every frame.
//
// Like the analyzer (AnalyzerModel.ts), it runs on the screen's own thread.
// The panel's settings come in from the JS thread through `settings`; the
// drawing watches `frame`.

interface ScopeState {
  scope: Scope;
  clock: AsunderClock;
}

export interface ScopeModel {
  /** Internal: the scope's memory (see core/Scope.ts). */
  state: SharedValue<ScopeState>;
  /** Where the front panel is set. Written from the panel (JS thread). */
  settings: SharedValue<ScopeSettings>;
  /** Goes up by 1 every time a sweep finishes, so the drawing knows to redraw. */
  frame: SharedValue<number>;
}

export function createScopeModel(settings: ScopeSettings): ScopeModel {
  // The noise seed comes from the clock (no unseeded randomness, CLAUDE.md).
  // Like the speaker's hiss, the scope's grains of hiss aren't meant to
  // match between phones; everything that shapes them does.
  const seed = Math.floor(Date.now());
  return {
    state: makeMutable<ScopeState>({
      scope: createScope(ScopeTuning.sampleRate, seed),
      clock: createClock(),
    }),
    settings: makeMutable(settings),
    frame: makeMutable(0),
  };
}

/**
 * Move the scope on by `dt` seconds, listening where the dial's needle is.
 * Called once per screen frame (ScopeScreen starts it).
 */
export function scopeModelFrame(model: ScopeModel, needle: BandPosition, dt: number): void {
  'worklet';
  const state = model.state.value;
  const finished = scopeAdvance(
    state.scope,
    dt,
    model.settings.value,
    needle,
    Date.now() / 1000,
    state.clock,
  );
  if (finished) {
    model.frame.value += 1;
  }
}
