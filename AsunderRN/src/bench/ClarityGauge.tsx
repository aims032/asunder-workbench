import { StyleSheet, Text, View } from 'react-native';

import type { ClarityState } from '../core';
import { useStore } from '../desk/Store';
import type { Store } from '../desk/Store';
import { MONOSPACED_FONT } from '../fonts';

// THE CLARITY GAUGE on the scope (wireframe, Dec 20): two upright bars.
//   Left  (CLR): rises the longer you hold the joystick up on a transmission.
//   Right (HER): her side. Starts full and drains while CLARITY is up.
// What moves them is in core/Clarity.ts. PLACEHOLDER LOOK: plain bars. The
// gauge's body is fixed artwork (Evan's); the two fills are what the app draws.

/** One upright bar, filled from the bottom by `amount` (0 to 1). */
function Bar({ amount, color }: { amount: number; color: string }) {
  return (
    <View style={styles.track}>
      <View style={{ height: `${Math.round(amount * 100)}%`, backgroundColor: color }} />
    </View>
  );
}

export function ClarityGauge({ state }: { state: Store<ClarityState> }) {
  const now = useStore(state);
  return (
    <View
      style={styles.body}
      accessible
      accessibilityLabel="Clarity gauge"
      accessibilityValue={{
        text: `Clarity ${Math.round(now.clarity * 100)} percent. Her side ${Math.round(now.reserve * 100)} percent.`,
      }}
    >
      <View style={styles.bars}>
        <Bar amount={now.clarity} color="#ffb020" />
        <Bar amount={now.reserve} color="#8e9499" />
      </View>
      <Text style={styles.label}>CLR · HER</Text>
    </View>
  );
}

const styles = StyleSheet.create({
  body: {
    width: 68,
    alignSelf: 'stretch',
    borderRadius: 6,
    backgroundColor: '#26292c',
    padding: 8,
    gap: 4,
  },
  bars: {
    flex: 1,
    flexDirection: 'row',
    justifyContent: 'space-between',
  },
  track: {
    width: 10,
    borderRadius: 2,
    backgroundColor: '#121314',
    justifyContent: 'flex-end', // the fill grows up from the bottom
    overflow: 'hidden',
  },
  label: {
    fontFamily: MONOSPACED_FONT,
    fontSize: 8,
    color: '#9aa1a6',
  },
});
