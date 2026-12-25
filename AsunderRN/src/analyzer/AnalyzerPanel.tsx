import { useCallback, useEffect, useState } from 'react';
import { StyleSheet, View } from 'react-native';
import type { SharedValue } from 'react-native-reanimated';

import { PanelKey } from '../controls/PanelKey';
import type { BandPosition } from '../core';
import { hapticTick } from '../haptics/Haptics';
import {
  bandWidthHz,
  hzLabel,
  initialPanel,
  panelChanged,
  panelKnobStep,
  panelNextTraceMode,
  panelNextView,
  panelPress,
  panelRbw,
  panelSpan,
  panelSweepSettings,
  spanLabel,
  TRACE_MODE_NAMES,
  VIEW_NAMES,
} from './AnalyzerControls';
import type { ActiveFunction, PanelState } from './AnalyzerControls';
import type { AnalyzerModel } from './AnalyzerModel';
import { AnalyzerScreen } from './AnalyzerScreen';
import { Knob } from './Knob';

// THE ANALYZER AS A WHOLE INSTRUMENT: the screen, a row of keys under it, and
// the big knob. The chassis, keys and knob are PLAIN PLACEHOLDERS (Confirmed
// Nov 20: "screen real, chassis plain"); Evan's artwork for them comes in
// Phase 4. Each key's look is in PanelKey (src/controls), apart from what it does.

const KNOB_SIZE = 64;

export function AnalyzerPanel({
  model,
  needle,
}: {
  model: AnalyzerModel;
  needle: SharedValue<BandPosition>;
}) {
  const [panel, setPanel] = useState<PanelState>(initialPanel);

  // Whenever the panel changes, hand the sweep its new settings.
  useEffect(() => {
    model.settings.value = panelSweepSettings(panel);
  }, [panel, model]);

  const press = useCallback((key: ActiveFunction) => {
    hapticTick(0.4);
    setPanel((p) => panelPress(p, key));
  }, []);

  const knobStep = useCallback((direction: number) => {
    setPanel((p) => {
      const next = panelKnobStep(p, direction);
      return panelChanged(p, next) ? next : p;
    });
  }, []);

  const nextTraceMode = useCallback(() => {
    hapticTick(0.4);
    setPanel(panelNextTraceMode);
    model.clearCount.value += 1; // a new trace mode starts a fresh trace
  }, [model]);

  const nextView = useCallback(() => {
    hapticTick(0.4);
    setPanel(panelNextView);
  }, []);

  // What each key shows under its name. The widths are read at the dial's
  // current spot, so they're only approximate as the dial moves (the screen's
  // own bottom line is the exact one).
  const here = needle.value;
  const spanValue = spanLabel(here, panelSpan(panel));
  const rbwValue =
    (panel.rbwIndex === null ? 'Auto ' : '#') + hzLabel(bandWidthHz(here, panelRbw(panel)));

  return (
    <View style={styles.chassis}>
      <View style={styles.screen}>
        <AnalyzerScreen model={model} needle={needle} panel={panel} />
      </View>
      <View style={styles.controls}>
        <View style={styles.keys}>
          <PanelKey name="SPAN" value={spanValue} lit={panel.active === 'span'} onPress={() => press('span')} />
          <PanelKey name="RES BW" value={rbwValue} lit={panel.active === 'rbw'} onPress={() => press('rbw')} />
          <PanelKey
            name="REF"
            value={`${panel.referenceDb} dBm`}
            lit={panel.active === 'reference'}
            onPress={() => press('reference')}
          />
          <PanelKey name="TRACE" value={TRACE_MODE_NAMES[panel.traceMode]} lit={false} onPress={nextTraceMode} />
          <PanelKey name="VIEW" value={VIEW_NAMES[panel.view]} lit={false} onPress={nextView} />
        </View>
        <Knob size={KNOB_SIZE} onStep={knobStep} />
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
  controls: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 8,
  },
  keys: {
    flex: 1,
    flexDirection: 'row',
    gap: 4,
  },
});
