import { useEffect } from 'react';
import { AppState, StyleSheet, View } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';

import { AnalyzerPanel } from './analyzer/AnalyzerPanel';
import type { Bench } from './Bench';
import { Joystick } from './bench/Joystick';
import { LockLamp } from './bench/LockLamp';
import { ClockLine } from './ClockLine';
import { currentBandDisplay } from './core';
import { BandScaleView } from './dial/BandScaleView';
import { DIAL_START } from './dial/DialModel';
import { DialView } from './dial/DialView';
import { EdgeWheelForm } from './dial/EdgeWheelForm';
import { Readout } from './Readout';
import { ScopePanel } from './scope/ScopePanel';

/**
 * The bench, laid out to Evan's wireframe of Dec 20 (the Figma file
 * "Asunder — Workbench Wireframes", frame "iPhone BENCH"). Top to bottom:
 * the clock line, the analyzer with its three keys, the scope with its four
 * keys and the CLARITY gauge, then a row with the readout, the LOCK lamp and
 * the joystick, then the printed scale and the wheel under the thumb.
 * Plain drawings only: the real look is Evan's artwork in Phase 4.
 */

/** How big the joystick is, in screen points (68 in the wireframe). */
const JOYSTICK_SIZE = 68;

export function ContentView({ bench }: { bench: Bench }) {
  const display = currentBandDisplay;
  const dial = bench.dial;
  // The parts of the screen to keep clear of (the home bar). The notch at
  // the top is handled by Screens.tsx, above the page switch.
  const insets = useSafeAreaInsets();

  // The radio turns on when the app opens, and comes back on if something
  // (a call, another app's audio) stopped it while the app was away.
  // If it was turned off on purpose, it stays off until the dial is touched.
  useEffect(() => {
    bench.audio.resumeIfOn();
    const watcher = AppState.addEventListener('change', (state) => {
      if (state === 'active') {
        bench.audio.resumeIfOn();
      }
    });
    return () => watcher.remove();
  }, [bench]);

  return (
    <View style={[styles.screen, { paddingBottom: insets.bottom }]}>
      <View style={styles.clockLine}>
        <ClockLine />
      </View>

      <View style={styles.analyzer}>
        <AnalyzerPanel
          model={bench.analyzer}
          needle={dial.needle}
          switchboard={bench.switchboard}
          mark={bench.mark}
        />
      </View>

      <View style={styles.scope}>
        <ScopePanel
          needle={dial.needle}
          switchboard={bench.switchboard}
          player={bench.player}
          clarity={bench.clarity.state}
        />
      </View>

      <View style={styles.readoutRow}>
        <View style={styles.readout}>
          <Readout needle={dial.needle} display={display} startAt={DIAL_START} />
        </View>
        <LockLamp status={bench.tuneIn.status} />
        <Joystick size={JOYSTICK_SIZE} across={dial.stickAcross} up={bench.stickUp} />
      </View>

      <View style={styles.scale}>
        <BandScaleView needle={dial.needle} display={display} />
      </View>

      {/* To try another dial form, swap EdgeWheelForm for it here. */}
      <View style={styles.wheel}>
        <DialView model={dial} form={EdgeWheelForm} />
      </View>
    </View>
  );
}

const styles = StyleSheet.create({
  screen: {
    flex: 1,
    backgroundColor: 'black',
  },
  clockLine: {
    alignItems: 'center',
    paddingTop: 12,
  },
  analyzer: {
    flex: 3,
    marginHorizontal: 10,
    marginTop: 10,
    marginBottom: 12,
  },
  scope: {
    // The wireframe gives the scope about two thirds of the analyzer's height.
    flex: 2,
    marginHorizontal: 10,
    marginBottom: 8,
  },
  readoutRow: {
    flexDirection: 'row',
    alignItems: 'center',
    marginHorizontal: 20,
    gap: 12,
  },
  readout: {
    flex: 1,
  },
  scale: {
    height: 44,
    marginHorizontal: 20,
    marginTop: 8,
  },
  wheel: {
    height: 72,
    marginHorizontal: 28,
    marginTop: 8,
    marginBottom: 16,
  },
});
