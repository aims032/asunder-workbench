import { useCallback, useEffect, useState } from 'react';
import { Pressable, StyleSheet, Text, View } from 'react-native';
import { useSharedValue } from 'react-native-reanimated';
import type { SharedValue } from 'react-native-reanimated';

import { ClarityGauge } from '../bench/ClarityGauge';
import {
  clarityFocus,
  SCOPE_JACK,
  SCOPE_KEYS,
  scopeAutoMode,
  scopeKnobLabel,
  scopePanelInitial,
  scopePanelTap,
  scopePanelTime,
  scopePanelTriggerLevel,
  scopePanelVolts,
} from '../core';
import type { BandPosition, ClarityState, ScopeKnob, ScopePanelState } from '../core';
import { useStore } from '../desk/Store';
import type { Store } from '../desk/Store';
import type { SwitchboardModel } from '../desk/SwitchboardModel';
import type { TransmissionPlayer } from '../desk/TransmissionPlayer';
import { MONOSPACED_FONT } from '../fonts';
import { hapticTick } from '../haptics/Haptics';
import { ScopeScreen } from './ScopeScreen';
import type { WaveSettings } from './WaveTrace';

// THE SCOPE, WHOLE: its screen, its four keys and the CLARITY gauge.
//
// HOW THE CONTROLS FIT (wireframe, Dec 20): four keys in two rows, with the
// gauge to their right.
//   CH 1    how tall our side's wave is drawn (Volts/div, channel 1).
//   CH 2    the same for her side (channel 2).
//   FOCUS   how sharp the beam is.
//   TRIG    the level the wave must climb through before each sweep starts.
// Each TAP moves that control one click and goes round again at the end
// (core/ScopePanel.ts). The big knob is gone. So is the mode switch: the
// scope picks Waveform, XY or Picture from the phone line patched into it
// (ScopeTuning.lineModes). Time, Position and Intensity have no key now and
// stay where they start.
//
// The beam is also held a little soft until you build CLARITY with the
// joystick (core/Clarity.ts): FOCUS sets how sharp it can get, CLARITY how
// much of that you have.
//
// PLACEHOLDER LOOK: plain boxes and words. The real panel (a classic bench
// scope, cream or grey) is Evan's artwork.
//
// Settings start fresh each time the app opens. Whether they should be
// remembered is still an open question, so nothing is saved.

/** The name printed on each key. */
const KEY_NAMES: Record<ScopeKnob, string> = {
  time: 'TIME',
  volts1: 'CH 1',
  volts2: 'CH 2',
  positionUp: 'V POS',
  positionAcross: 'H POS',
  intensity: 'INTEN',
  focus: 'FOCUS',
  trigger: 'TRIG',
};

/** The full name a screen reader says for each key. */
const KEY_SPOKEN: Record<ScopeKnob, string> = {
  time: 'Time per division',
  volts1: 'Volts per division, channel 1',
  volts2: 'Volts per division, channel 2',
  positionUp: 'Vertical position',
  positionAcross: 'Horizontal position',
  intensity: 'Intensity',
  focus: 'Focus',
  trigger: 'Trigger level',
};

/**
 * CLARITY is worked out many times a second, but the beam only needs
 * redrawing when its sharpness has changed enough to see: this many steps
 * from soft to sharp.
 */
const FOCUS_STEPS = 20;

/** The settings the drawing reads every frame, worked out from the panel. */
function waveSettings(panel: ScopePanelState): WaveSettings {
  return {
    timePerDivision: scopePanelTime(panel),
    voltsPerDivision: scopePanelVolts(panel, 1),
    voltsPerDivision2: scopePanelVolts(panel, 2),
    positionUp: panel.positionUp,
    positionAcross: panel.positionAcross,
    triggerLevel: scopePanelTriggerLevel(panel),
  };
}

/** One control's key: its name and value. Tap to move it one click. */
function PanelKey({
  knob,
  value,
  onTap,
}: {
  knob: ScopeKnob;
  value: string;
  onTap: (knob: ScopeKnob) => void;
}) {
  return (
    <Pressable
      style={styles.key}
      onPress={() => onTap(knob)}
      accessibilityRole="button"
      accessibilityLabel={KEY_SPOKEN[knob]}
      accessibilityValue={{ text: value }}
    >
      <Text style={styles.keyName}>{KEY_NAMES[knob]}</Text>
      <Text style={styles.keyValue} numberOfLines={1}>
        {value}
      </Text>
    </Pressable>
  );
}

export function ScopePanel({
  needle,
  switchboard,
  player,
  clarity,
}: {
  needle: SharedValue<BandPosition>;
  switchboard: SwitchboardModel;
  player: TransmissionPlayer;
  /** The CLARITY gauge's two bars (bench/ClarityModel.ts). */
  clarity: Store<ClarityState>;
}) {
  const [panel, setPanel] = useState<ScopePanelState>(scopePanelInitial);

  // Whenever a key is tapped, hand the drawing its new settings.
  const settings = useSharedValue<WaveSettings>(waveSettings(panel));
  useEffect(() => {
    settings.value = waveSettings(panel);
  }, [panel, settings]);

  const tap = useCallback((knob: ScopeKnob) => {
    hapticTick(0.4);
    setPanel((p) => scopePanelTap(p, knob));
  }, []);

  // How the scope draws follows the line patched into it.
  const board = useStore(switchboard.board);
  const mode = scopeAutoMode(board.cables[SCOPE_JACK] ?? null);

  // The beam's sharpness: the FOCUS key, held back until CLARITY is built.
  const held = useStore(clarity).clarity;
  const focus = clarityFocus(panel.focus, Math.round(held * FOCUS_STEPS) / FOCUS_STEPS);

  return (
    <View style={styles.chassis}>
      <View style={styles.screen}>
        <ScopeScreen
          needle={needle}
          switchboard={switchboard}
          player={player}
          mode={mode}
          settings={settings}
          intensity={panel.intensity}
          focus={focus}
        />
      </View>

      <View style={styles.controls}>
        <View style={styles.keys}>
          {SCOPE_KEYS.map((knob) => (
            <PanelKey key={knob} knob={knob} value={scopeKnobLabel(panel, knob)} onTap={tap} />
          ))}
        </View>
        <ClarityGauge state={clarity} />
      </View>
    </View>
  );
}

const styles = StyleSheet.create({
  chassis: {
    flex: 1,
    backgroundColor: '#1b1d1f',
    borderRadius: 14,
    padding: 8,
  },
  screen: {
    flex: 1,
  },
  controls: {
    flexDirection: 'row',
    alignItems: 'stretch',
    marginTop: 8,
    gap: 8,
  },
  keys: {
    flex: 1,
    flexDirection: 'row',
    flexWrap: 'wrap',
    gap: 6,
  },
  key: {
    // Two keys to a row.
    flexBasis: '45%',
    flexGrow: 1,
    paddingVertical: 6,
    borderRadius: 6,
    backgroundColor: '#26292c',
    alignItems: 'center',
  },
  keyName: {
    fontFamily: MONOSPACED_FONT,
    fontSize: 10,
    color: '#e6e6e6',
  },
  keyValue: {
    fontFamily: MONOSPACED_FONT,
    fontSize: 10,
    color: '#9aa1a6',
    marginTop: 2,
  },
});
