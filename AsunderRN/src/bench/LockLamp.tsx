import { StyleSheet, Text, View } from 'react-native';

import { useStore } from '../desk/Store';
import type { Store } from '../desk/Store';
import { MONOSPACED_FONT } from '../fonts';
import type { TuneInStatus } from '../tunein/TuneInWatcher';

/**
 * Placeholder LOCK lamp, beside the readout (moved there from the analyzer's
 * keys by the Dec 20 wireframe). Dark until the dial is locked on a
 * transmission, then it brightens over the hold
 * (TuneInTuning.lockHoldSeconds) and stays fully lit once Bess has printed
 * it. It says nothing about how close you are before that: finding it is
 * your job, the analyzer's picture is the guide.
 */
export function LockLamp({ status }: { status: Store<TuneInStatus> }) {
  const now = useStore(status);
  const glow = now.stage === 'locked' ? 0.35 + 0.65 * now.hold : 0;
  return (
    <View
      style={styles.lamp}
      accessible
      accessibilityLabel="Lock lamp"
      accessibilityValue={{ text: now.stage === 'locked' ? 'Locked' : 'Not locked' }}
    >
      <View style={[styles.light, { opacity: 0.15 + 0.85 * glow }]} />
      <Text style={styles.word}>LOCK</Text>
    </View>
  );
}

const styles = StyleSheet.create({
  lamp: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 5,
  },
  light: {
    width: 9,
    height: 9,
    borderRadius: 4.5,
    backgroundColor: '#ffb020', // amber, like the lit keys
  },
  word: {
    fontFamily: MONOSPACED_FONT,
    fontSize: 9,
    color: '#d9d9d9',
  },
});
