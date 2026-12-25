import { useEffect } from 'react';
import { AppState, StyleSheet, View } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';

import { AnalyzerPanel } from './analyzer/AnalyzerPanel';
import type { Bench } from './Bench';
import { ClockLine } from './ClockLine';
import { currentBandDisplay, ScopeTuning } from './core';
import { BandScaleView } from './dial/BandScaleView';
import { DIAL_START } from './dial/DialModel';
import { DialView } from './dial/DialView';
import { EdgeWheelForm } from './dial/EdgeWheelForm';
import { Readout } from './Readout';
import { ScopePanel } from './scope/ScopePanel';

/**
 * The bench, placeholder layout: the clock up top, the spectrum analyzer
 * (Confirmed Nov 20: analyzer on top, dial at the bottom), the scope under
 * it, then the readout, scale and wheel under the thumb. All three
 * instruments stay on the one page (Confirmed, Instruments 10). Plain
 * drawings only: the real look is Evan's artwork in Phase 4.
 *
 * How much room each instrument gets is Open (Instruments §0). The split
 * here is a placeholder: the analyzer takes 1 share of the height and the
 * scope ScopeTuning.benchShare.
 */
export function ContentView({ bench }: { bench: Bench }) {
  const display = currentBandDisplay;
  const dial = bench.dial;
  // The parts of the screen to keep clear of (the notch, the home bar).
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
    <View style={[styles.screen, { paddingTop: insets.top, paddingBottom: insets.bottom }]}>
      <View style={styles.clockLine}>
        <ClockLine />
      </View>

      <View style={styles.analyzer}>
        <AnalyzerPanel model={bench.analyzer} needle={dial.needle} />
      </View>

      <View style={styles.scope}>
        <ScopePanel model={bench.scope} needle={dial.needle} />
      </View>

      <Readout needle={dial.needle} display={display} startAt={DIAL_START} />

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
    flex: 1,
    marginHorizontal: 10,
    marginTop: 10,
  },
  scope: {
    flex: ScopeTuning.benchShare,
    marginHorizontal: 10,
    marginTop: 8,
    marginBottom: 12,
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
