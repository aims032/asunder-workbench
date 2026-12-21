import { signalMarkPrintout, signalPosition, TRANSMISSION_SCHEDULE } from '../core';
import type { BandPosition } from '../core';
import type { PrinterModel } from '../desk/PrinterModel';
import { createStore } from '../desk/Store';
import type { Store } from '../desk/Store';
import { clockText } from '../tunein/TuneInWatcher';
import type { TuneInStatus } from '../tunein/TuneInWatcher';

// THE MARK KEY (wireframe, Dec 20): pins a transmission once you've found it.
//
// Press MARK while the dial is locked on a transmission and three things
// happen: the key's lamp lights, a thin line on the analyzer stays on that
// spot even when you tune away, and Bess prints a short MARK slip.
// Press it anywhere else and the pin (if there is one) is taken off.
//
// PLACEHOLDERS, Evan's to decide: what the slip says, whether you can hold
// more than one pin, and whether a pin is remembered between sessions (for
// now: one pin, forgotten when the app closes).

export interface MarkPin {
  /** The schedule id of the pinned transmission. */
  id: string;
  /** Where on the band it sits. */
  position: BandPosition;
}

export interface MarkModel {
  /** What is pinned right now, or null. */
  pin: Store<MarkPin | null>;
  /** The key was pressed. Gives back true if something is pinned afterwards. */
  press(): boolean;
}

export function createMarkModel(tuneIn: Store<TuneInStatus>, printer: PrinterModel): MarkModel {
  const pin = createStore<MarkPin | null>(null);
  return {
    pin,
    press() {
      const status = tuneIn.get();
      const entry =
        status.stage === 'locked' ? TRANSMISSION_SCHEDULE.find((e) => e.id === status.nearestId) : undefined;
      if (entry === undefined) {
        pin.set(null);
        return false;
      }
      const now = Date.now() / 1000;
      pin.set({ id: entry.id, position: signalPosition(entry) });
      printer.receive(signalMarkPrintout(entry, now, clockText(now)));
      return true;
    },
  };
}
