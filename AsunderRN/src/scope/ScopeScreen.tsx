import { BlurMask, Canvas, Path, Rect, Skia } from '@shopify/react-native-skia';
import { useCallback, useEffect, useMemo, useState } from 'react';
import { StyleSheet, Text, View } from 'react-native';
import { useDerivedValue, useFrameCallback, useSharedValue } from 'react-native-reanimated';
import type { FrameInfo, SharedValue } from 'react-native-reanimated';
import { scheduleOnRN } from 'react-native-worklets';

import { ScopeTuning } from '../core';
import type { BandPosition } from '../core';
import { MONOSPACED_FONT } from '../fonts';
import {
  scopeCursorLabel,
  scopePhaseDegrees,
  scopeSecondsPerDivision,
  scopeTimeLabel,
  scopeVoltsLabel,
  scopeVoltsPerDivision,
} from './ScopeControls';
import type { ScopePanelState } from './ScopeControls';
import { scopeModelFrame } from './ScopeModel';
import type { ScopeModel } from './ScopeModel';

// THE SCOPE'S SCREEN: a glowing trace behind a 10 x 8 grid, like the tube of
// an analog oscilloscope (Instruments §5: "drawn as a real analog
// oscilloscope"). Which real scope it's modeled on is Open (Color.md), so
// this is a plain stand-in: the grid, the trace, a small mark for the trigger
// level, and one line of settings underneath (a real tube shows no words;
// that line is a placeholder until the panel art carries the settings).
//
// The colors below are placeholders that Evan can change in one place.

/** Screen colors. Green trace: the classic scope phosphor, and it sets the scope apart from the amber analyzer. */
const SCREEN = {
  glass: '#060a08',
  grid: '#24302a',
  axis: '#3a4a42',
  trace: '#7dff9a',
  trigger: '#ffb020',
  dimText: '#7d858a',
};

/** How many times a second the "Trig'd / Auto" word may change. */
const STATUS_RATE = 4;

export function ScopeScreen({
  model,
  needle,
  panel,
}: {
  model: ScopeModel;
  needle: SharedValue<BandPosition>;
  panel: ScopePanelState;
}) {
  const [size, setSize] = useState({ width: 0, height: 0 });
  const [triggered, setTriggered] = useState(false);

  // The gain, copied over to the screen thread for the drawing.
  const voltsPerDivision = useSharedValue(scopeVoltsPerDivision(panel));
  useEffect(() => {
    voltsPerDivision.value = scopeVoltsPerDivision(panel);
  }, [panel, voltsPerDivision]);

  // MARK: Running the scope

  const lastStatusTime = useSharedValue(0);
  const shownTriggered = useSharedValue(false);
  const showTriggered = useCallback((t: boolean) => setTriggered(t), []);

  // (useCallback keeps this the same function between redraws; otherwise
  // the frame loop would be taken down and set up again every redraw.)
  const onFrame = useCallback(
    (info: FrameInfo) => {
      'worklet';
      const dt =
        info.timeSincePreviousFrame === null ? 1 / 60 : info.timeSincePreviousFrame / 1000;
      scopeModelFrame(model, needle.value, dt);

      // The status word only updates a few times a second, and only when it changes.
      const now = model.state.value.scope.triggered;
      if (
        now !== shownTriggered.value &&
        info.timestamp - lastStatusTime.value > 1000 / STATUS_RATE
      ) {
        lastStatusTime.value = info.timestamp;
        shownTriggered.value = now;
        scheduleOnRN(showTriggered, now);
      }
    },
    [model, needle, lastStatusTime, shownTriggered, showTriggered],
  );
  useFrameCallback(onFrame);

  // MARK: Drawing

  const across = ScopeTuning.divisionsAcross;
  const up = ScopeTuning.divisionsUp;

  // The grid, drawn once per size.
  const grid = useMemo(() => {
    const builder = Skia.PathBuilder.Make();
    for (let i = 0; i <= across; i += 1) {
      const x = (i / across) * size.width;
      builder.moveTo(x, 0).lineTo(x, size.height);
    }
    for (let i = 0; i <= up; i += 1) {
      const y = (i / up) * size.height;
      builder.moveTo(0, y).lineTo(size.width, y);
    }
    return builder.build();
  }, [size.width, size.height, across, up]);

  // The two middle lines, a little brighter, with the small ticks a scope has along them.
  const axes = useMemo(() => {
    const builder = Skia.PathBuilder.Make();
    const midX = size.width / 2;
    const midY = size.height / 2;
    builder.moveTo(midX, 0).lineTo(midX, size.height);
    builder.moveTo(0, midY).lineTo(size.width, midY);
    const tick = 2;
    for (let i = 0; i <= across * 5; i += 1) {
      const x = (i / (across * 5)) * size.width;
      builder.moveTo(x, midY - tick).lineTo(x, midY + tick);
    }
    for (let i = 0; i <= up * 5; i += 1) {
      const y = (i / (up * 5)) * size.height;
      builder.moveTo(midX - tick, y).lineTo(midX + tick, y);
    }
    return builder.build();
  }, [size.width, size.height, across, up]);

  // The trigger level: a small pointer on the left edge (Time mode only).
  const triggerMark = useMemo(() => {
    const builder = Skia.PathBuilder.Make();
    if (panel.mode === 'time' && size.height > 0) {
      const y = size.height / 2 - panel.triggerDivisions * (size.height / up);
      builder.moveTo(0, y - 4).lineTo(6, y).lineTo(0, y + 4).close();
    }
    return builder.build();
  }, [panel.mode, panel.triggerDivisions, size.height, up]);

  // The trace, remade each time a sweep finishes.
  const tracePath = useDerivedValue(() => {
    model.frame.value; // redraw when a new sweep is in
    const scope = model.state.value.scope;
    const builder = Skia.PathBuilder.Make();
    const n = scope.count;
    if (n < 2 || size.width === 0) {
      return builder.build();
    }
    const midY = size.height / 2;
    const perVoltUp = size.height / up / voltsPerDivision.value;

    if (scope.pictureMode === 'xy') {
      // One signal across, the other up, both at the same gain.
      const midX = size.width / 2;
      const perVoltAcross = size.width / across / voltsPerDivision.value;
      builder.moveTo(midX + scope.x[0] * perVoltAcross, midY - scope.y[0] * perVoltUp);
      for (let i = 1; i < n; i += 1) {
        builder.lineTo(midX + scope.x[i] * perVoltAcross, midY - scope.y[i] * perVoltUp);
      }
    } else {
      // Time across, level up.
      const dx = size.width / (n - 1);
      builder.moveTo(0, midY - scope.y[0] * perVoltUp);
      for (let i = 1; i < n; i += 1) {
        builder.lineTo(i * dx, midY - scope.y[i] * perVoltUp);
      }
    }
    return builder.build();
  });

  // MARK: The line of settings under the glass

  const volts = `${scopeVoltsLabel(scopeVoltsPerDivision(panel))}/div`;
  const status =
    panel.mode === 'time'
      ? `${scopeTimeLabel(scopeSecondsPerDivision(panel))}/div  ${volts}  ${triggered ? "Trig'd" : 'Auto'}`
      : `X dial  Y ${scopeCursorLabel(panel)}  ${scopePhaseDegrees(panel)}°`;

  return (
    <View style={styles.screen}>
      <View
        style={styles.glass}
        onLayout={(event) =>
          setSize({ width: event.nativeEvent.layout.width, height: event.nativeEvent.layout.height })
        }
      >
        <Canvas style={StyleSheet.absoluteFill}>
          <Rect x={0} y={0} width={size.width} height={size.height} color={SCREEN.glass} />
          <Path path={grid} style="stroke" strokeWidth={1} color={SCREEN.grid} />
          <Path path={axes} style="stroke" strokeWidth={1} color={SCREEN.axis} />
          {/* The glow: the same trace, wider and blurred, underneath. */}
          <Path
            path={tracePath}
            style="stroke"
            strokeWidth={3}
            color={SCREEN.trace}
            opacity={ScopeTuning.traceGlowOpacity}
          >
            <BlurMask blur={ScopeTuning.traceGlow} style="normal" />
          </Path>
          <Path path={tracePath} style="stroke" strokeWidth={1.2} color={SCREEN.trace} />
          <Path path={triggerMark} style="fill" color={SCREEN.trigger} />
        </Canvas>
      </View>
      <Text style={styles.status} numberOfLines={1}>
        {status}
      </Text>
    </View>
  );
}

const styles = StyleSheet.create({
  screen: {
    flex: 1,
    backgroundColor: SCREEN.glass,
    borderRadius: 4,
    padding: 6,
  },
  glass: {
    flex: 1,
    overflow: 'hidden',
  },
  status: {
    fontFamily: MONOSPACED_FONT,
    fontSize: 9,
    color: SCREEN.dimText,
    marginTop: 4,
  },
});
