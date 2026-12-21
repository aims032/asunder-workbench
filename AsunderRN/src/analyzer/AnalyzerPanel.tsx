import { useCallback, useEffect, useState } from 'react';
import { Pressable, StyleSheet, Text, View } from 'react-native';
import type { SharedValue } from 'react-native-reanimated';

import type { MarkModel } from '../bench/MarkModel';
import { ANALYZER_JACK, currentBandDisplay } from '../core';
import type { BandPosition } from '../core';
import { useStore } from '../desk/Store';
import type { SwitchboardModel } from '../desk/SwitchboardModel';
import { MONOSPACED_FONT } from '../fonts';
import { hapticTick } from '../haptics/Haptics';
import {
  initialPanel,
  panelNextTraceMode,
  panelSpan,
  panelSweepSettings,
  panelTapSpan,
  spanLabel,
  TRACE_MODE_NAMES,
} from './AnalyzerControls';
import type { PanelState } from './AnalyzerControls';
import type { AnalyzerInput, AnalyzerModel } from './AnalyzerModel';
import { AnalyzerScreen } from './AnalyzerScreen';

// THE ANALYZER AS A WHOLE INSTRUMENT: the screen and a row of keys under it.
// The chassis and keys are PLAIN PLACEHOLDERS (Confirmed Nov 20: "screen
// real, chassis plain"); Evan's artwork for them comes in Phase 4. Each key's
// look is in PanelKey, apart from what it does.
//
// THE KEYS (wireframe, Dec 20): three, each one tap.
//   SPAN   how wide a slice of the band the screen shows. Each tap is one
//          step closer in, then back round to the whole band.
//   TRACE  how the trace is drawn (Clear Write, Average, Max Hold).
//   MARK   pins the transmission you're locked on (bench/MarkModel.ts).
// The big knob is gone: the joystick beside the readout fine-tunes instead.
// RES BW, REF, VIEW and INPUT have no key now. The first three stay where
// they start; the input follows the cord board (see below).

/** Placeholder key: a plain box with its name, and its setting under it. Lit when active. */
function PanelKey({
  name,
  value,
  lit,
  lamp = false,
  onPress,
}: {
  name: string;
  value: string;
  lit: boolean;
  /** Give the key a small lamp in its corner, bright when `lit` (the MARK key). */
  lamp?: boolean;
  onPress: () => void;
}) {
  return (
    <Pressable
      onPress={onPress}
      style={[styles.key, lit && styles.keyLit]}
      accessibilityRole="button"
      accessibilityLabel={name}
      accessibilityValue={{ text: value }}
    >
      {lamp ? <View style={[styles.keyLamp, { opacity: lit ? 1 : 0.2 }]} /> : null}
      <Text style={styles.keyName}>{name}</Text>
      <Text style={styles.keyValue} numberOfLines={1}>
        {value}
      </Text>
    </Pressable>
  );
}

export function AnalyzerPanel({
  model,
  needle,
  switchboard,
  mark,
}: {
  model: AnalyzerModel;
  needle: SharedValue<BandPosition>;
  switchboard: SwitchboardModel;
  mark: MarkModel;
}) {
  const [keys, setKeys] = useState<PanelState>(initialPanel);

  // THE INPUT PICKS ITSELF (Dec 20: the INPUT key left the panel). Plug the
  // analyzer's cord into a phone line on the desk and it reads that line;
  // pull it out and it goes back to the radio band.
  const board = useStore(switchboard.board);
  const input: AnalyzerInput = board.cables[ANALYZER_JACK] ? 'line' : 'band';
  const panel: PanelState = { ...keys, input };

  // Whenever the keys or the input change, hand the sweep its new settings.
  useEffect(() => {
    model.settings.value = panelSweepSettings(keys);
    model.input.value = input;
  }, [keys, input, model]);

  const tapSpan = useCallback(() => {
    hapticTick(0.4);
    setKeys(panelTapSpan);
  }, []);

  const nextTraceMode = useCallback(() => {
    hapticTick(0.4);
    setKeys(panelNextTraceMode);
    model.clearCount.value += 1; // a new trace mode starts a fresh trace
  }, [model]);

  // MARK: a firm tick when it pins something, a soft one when it doesn't.
  const pin = useStore(mark.pin);
  const pressMark = useCallback(() => {
    hapticTick(mark.press() ? 0.8 : 0.2);
  }, [mark]);

  // What each key shows under its name. The span is read at the dial's
  // current spot, so it's only approximate as the dial moves (the screen's
  // own bottom line is the exact one).
  const spanValue = spanLabel(needle.value, panelSpan(panel));
  const markValue =
    pin === null
      ? '---'
      : `${currentBandDisplay.labelAt(pin.position)} ${currentBandDisplay.unitAt(pin.position)}`;

  return (
    <View style={styles.chassis}>
      <View style={styles.screen}>
        <AnalyzerScreen model={model} needle={needle} panel={panel} pinned={pin?.position ?? null} />
      </View>
      <View style={styles.keys}>
        <PanelKey name="SPAN" value={spanValue} lit={false} onPress={tapSpan} />
        <PanelKey name="TRACE" value={TRACE_MODE_NAMES[panel.traceMode]} lit={false} onPress={nextTraceMode} />
        <PanelKey name="MARK" value={markValue} lit={pin !== null} lamp onPress={pressMark} />
      </View>
    </View>
  );
}

const styles = StyleSheet.create({
  // Placeholder chassis: a plain dark-gray faceplate.
  chassis: {
    flex: 1,
    backgroundColor: '#1c1e20',
    borderRadius: 8,
    padding: 8,
    gap: 8,
  },
  screen: {
    flex: 1,
  },
  keys: {
    flexDirection: 'row',
    gap: 6,
  },
  keyLamp: {
    position: 'absolute',
    left: 6,
    top: 6,
    width: 6,
    height: 6,
    borderRadius: 3,
    backgroundColor: '#ffb020',
  },
  key: {
    flex: 1,
    paddingVertical: 6,
    paddingHorizontal: 2,
    borderRadius: 4,
    backgroundColor: '#2e3134',
    borderWidth: 1,
    borderColor: '#2e3134',
    alignItems: 'center',
  },
  keyLit: {
    borderColor: '#ffb020', // amber: something is pinned
  },
  keyName: {
    fontFamily: MONOSPACED_FONT,
    fontSize: 9,
    color: '#d9d9d9',
  },
  keyValue: {
    fontFamily: MONOSPACED_FONT,
    fontSize: 8,
    color: '#8e8e93',
    marginTop: 2,
  },
});
