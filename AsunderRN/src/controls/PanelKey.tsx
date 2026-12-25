import { Pressable, StyleSheet, Text } from 'react-native';

import { MONOSPACED_FONT } from '../fonts';

/**
 * Placeholder front-panel key, shared by the analyzer and the scope: a plain
 * box with its name, and its setting under it. Lit when it's the one the
 * knob changes. Evan's artwork replaces this picture in Phase 4; what each
 * key does lives in the panels, not here.
 */
export function PanelKey({
  name,
  value,
  lit,
  onPress,
}: {
  name: string;
  value: string;
  lit: boolean;
  onPress: () => void;
}) {
  return (
    <Pressable onPress={onPress} style={[styles.key, lit && styles.keyLit]}>
      <Text style={styles.keyName}>{name}</Text>
      <Text style={styles.keyValue} numberOfLines={1}>
        {value}
      </Text>
    </Pressable>
  );
}

const styles = StyleSheet.create({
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
    borderColor: '#ffb020', // amber: "this is what the knob changes"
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
