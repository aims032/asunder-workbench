import { useCallback, useEffect, useState } from 'react';
import { StyleSheet, View } from 'react-native';
import type { SharedValue } from 'react-native-reanimated';

import { Knob } from '../analyzer/Knob';
import { PanelKey } from '../controls/PanelKey';
import { ScopeTuning } from '../core';
import type { BandPosition } from '../core';
import { DIAL_START } from '../dial/DialModel';
import { hapticTick } from '../haptics/Haptics';
import {
  initialScopePanel,
  SCOPE_MODE_NAMES,
  scopeCursorLabel,
  scopeKnobStep,
  scopeNextMode,
  scopePanelChanged,
  scopePanelSettings,
  scopePhaseDegrees,
  scopePress,
  scopeSecondsPerDivision,
  scopeTimeLabel,
  scopeTriggerLabel,
  scopeVoltsLabel,
  scopeVoltsPerDivision,
} from './ScopeControls';
import type { ScopeFunction, ScopePanelState } from './ScopeControls';
import type { ScopeModel } from './ScopeModel';
import { ScopeScreen } from './ScopeScreen';

// THE SCOPE AS A WHOLE INSTRUMENT: the screen on the left, its keys and knob
// on the right. The chassis, keys and knob are PLAIN PLACEHOLDERS, the same
// ones the analyzer uses; Evan's artwork for them comes in Phase 4, and which
// real oscilloscope it's modeled on is still Open (Color.md).

const KNOB_SIZE = 56;

export function ScopePanel({
  model,
  needle,
}: {
  model: ScopeModel;
  needle: SharedValue<BandPosition>;
}) {
  const [panel, setPanel] = useState<ScopePanelState>(() => initialScopePanel(DIAL_START));

  // Whenever the panel changes, hand the scope its new settings.
  useEffect(() => {
    model.settings.value = scopePanelSettings(panel);
  }, [panel, model]);

  const press = useCallback(
    (key: ScopeFunction) => {
      hapticTick(0.4);
      // (The dial's position is read here, at the moment of the press.)
      const dial = needle.value;
      setPanel((p) => scopePress(p, key, dial));
    },
    [needle],
  );

  const knobStep = useCallback((direction: number) => {
    setPanel((p) => {
      const next = scopeKnobStep(p, direction);
      return scopePanelChanged(p, next) ? next : p;
    });
  }, []);

  const nextMode = useCallback(() => {
    hapticTick(0.4);
    setPanel(scopeNextMode);
  }, []);

  const lit = (key: ScopeFunction) => panel.active === key;
  const volts = scopeVoltsLabel(scopeVoltsPerDivision(panel));

  return (
    <View style={styles.chassis}>
      <View style={styles.screen}>
        <ScopeScreen model={model} needle={needle} panel={panel} />
      </View>

      <View style={styles.controls}>
        {/* MODE and VOLTS are in both modes, so they keep their places. */}
        <View style={styles.keyRow}>
          <PanelKey name="MODE" value={SCOPE_MODE_NAMES[panel.mode]} lit={false} onPress={nextMode} />
          <PanelKey name="VOLTS" value={volts} lit={lit('volts')} onPress={() => press('volts')} />
        </View>
        {panel.mode === 'time' ? (
          <>
            <View style={styles.keyRow}>
              <PanelKey
                name="TIME"
                value={scopeTimeLabel(scopeSecondsPerDivision(panel))}
                lit={lit('time')}
                onPress={() => press('time')}
              />
              <PanelKey
                name="TRIG"
                value={scopeTriggerLabel(panel)}
                lit={lit('trigger')}
                onPress={() => press('trigger')}
              />
            </View>
            <View style={styles.keyRow} />
          </>
        ) : (
          <>
            <View style={styles.keyRow}>
              <PanelKey
                name="CH 2"
                value={scopeCursorLabel(panel)}
                lit={lit('cursor')}
                onPress={() => press('cursor')}
              />
              <PanelKey
                name="PHASE"
                value={`${scopePhaseDegrees(panel)}°`}
                lit={lit('phase')}
                onPress={() => press('phase')}
              />
            </View>
            <View style={styles.keyRow}>
              <PanelKey
                name="PERSIST"
                value={scopeTimeLabel(ScopeTuning.persistSteps[panel.persistIndex])}
                lit={lit('persist')}
                onPress={() => press('persist')}
              />
              <View style={styles.noKey} />
            </View>
          </>
        )}
        <View style={styles.knob}>
          <Knob size={KNOB_SIZE} onStep={knobStep} />
        </View>
      </View>
    </View>
  );
}

const styles = StyleSheet.create({
  // Placeholder chassis: the same plain dark-gray faceplate as the analyzer.
  chassis: {
    flex: 1,
    flexDirection: 'row',
    backgroundColor: '#1c1e20',
    borderRadius: 8,
    padding: 8,
    gap: 8,
  },
  screen: {
    flex: 1,
  },
  controls: {
    width: 124,
    gap: 4,
  },
  keyRow: {
    flexDirection: 'row',
    gap: 4,
    minHeight: 30,
  },
  /** An empty place where a key would be, so the key beside it keeps its width. */
  noKey: {
    flex: 1,
  },
  knob: {
    flex: 1,
    alignItems: 'center',
    justifyContent: 'center',
  },
});
