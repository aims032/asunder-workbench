import { initialPanel, panelSweepSettings } from './analyzer/AnalyzerControls';
import { createAnalyzerModel } from './analyzer/AnalyzerModel';
import type { AnalyzerModel } from './analyzer/AnalyzerModel';
import { createReceiverAudio } from './audio/ReceiverAudio';
import type { ReceiverAudio } from './audio/ReceiverAudio.types';
import { createDialModel, DIAL_START } from './dial/DialModel';
import type { DialModel } from './dial/DialModel';
import { initialScopePanel, scopePanelSettings } from './scope/ScopeControls';
import { createScopeModel } from './scope/ScopeModel';
import type { ScopeModel } from './scope/ScopeModel';

/**
 * Everything on the bench, made once when the app opens and kept for as long
 * as it runs: the radio's sound, the dial, the analyzer and the scope.
 *
 * It's made in App.tsx (not inside a screen) because React can re-create
 * screens whenever it likes, and there must only ever be one radio.
 */
export interface Bench {
  audio: ReceiverAudio;
  dial: DialModel;
  analyzer: AnalyzerModel;
  scope: ScopeModel;
}

export function createBench(): Bench {
  const audio = createReceiverAudio();
  return {
    audio: audio,
    dial: createDialModel(audio),
    analyzer: createAnalyzerModel(panelSweepSettings(initialPanel()), DIAL_START),
    scope: createScopeModel(scopePanelSettings(initialScopePanel(DIAL_START))),
  };
}
