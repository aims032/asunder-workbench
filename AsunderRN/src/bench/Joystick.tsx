import { Canvas, Circle } from '@shopify/react-native-skia';
import { StyleSheet, View } from 'react-native';
import { GestureDetector, usePanGesture } from 'react-native-gesture-handler';
import { Easing, useDerivedValue, withTiming } from 'react-native-reanimated';
import type { SharedValue } from 'react-native-reanimated';

import { BenchTuning } from '../core';

// THE JOYSTICK (wireframe, Dec 20): one stick in place of the two round knobs.
//   - Left/right fine-tunes the dial (the dial reads `across`; DialModel.ts).
//   - Up/down builds CLARITY on the scope (ClarityModel.ts reads `up`).
//
// This file is only the stick itself: it follows the thumb and writes where
// it is into the two boxes it is given. It doesn't know what they're used for.
// The behavior (Joystick) and the picture (StickFace) are separate, so Evan's
// art can replace StickFace without touching the dragging.

/** `x` kept between -1 and 1. */
function limit(x: number): number {
  'worklet';
  return x < -1 ? -1 : x > 1 ? 1 : x;
}

/** Placeholder picture: a dark well with a lighter cap that follows the thumb. */
function StickFace({
  across,
  up,
  size,
}: {
  across: SharedValue<number>;
  up: SharedValue<number>;
  size: number;
}) {
  const r = size / 2;
  // The cap can travel this far from the middle before it meets the rim.
  const travel = r * 0.45;
  const capX = useDerivedValue(() => r + across.value * travel);
  const capY = useDerivedValue(() => r - up.value * travel); // up on screen is a smaller y
  return (
    <Canvas style={StyleSheet.absoluteFill}>
      <Circle cx={r} cy={r} r={r - 1} color="#232527" />
      <Circle cx={r} cy={r} r={r - 1} color="#5a5e62" style="stroke" strokeWidth={1} />
      <Circle cx={capX} cy={capY} r={r * 0.5} color="#4a4e52" />
      <Circle cx={capX} cy={capY} r={r * 0.22} color="#8e9499" />
    </Canvas>
  );
}

export function Joystick({
  size,
  across,
  up,
}: {
  size: number;
  /** Where the stick is, left to right: -1 to 1. Written here. */
  across: SharedValue<number>;
  /** Where the stick is, down to up: -1 to 1. Written here. */
  up: SharedValue<number>;
}) {
  // A thumb moved this far from where it came down is a full push.
  const fullPush = size * 0.45;

  const drag = usePanGesture({
    minDistance: 0,
    onUpdate: (touch) => {
      'worklet';
      across.value = limit(touch.translationX / fullPush);
      up.value = limit(-touch.translationY / fullPush);
    },
    onFinalize: () => {
      'worklet';
      // Let go: it springs back to the middle.
      const back = { duration: BenchTuning.stickReturnSeconds * 1000, easing: Easing.out(Easing.quad) };
      across.value = withTiming(0, back);
      up.value = withTiming(0, back);
    },
  });

  return (
    <GestureDetector gesture={drag} touchAction="none" userSelect="none">
      <View
        collapsable={false}
        style={{ width: size, height: size }}
        accessible
        accessibilityLabel="Joystick. Left and right fine-tune the dial. Up and down set the scope's clarity."
      >
        <StickFace across={across} up={up} size={size} />
      </View>
    </GestureDetector>
  );
}
