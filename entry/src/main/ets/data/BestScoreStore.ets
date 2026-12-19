import { common } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { preferences } from '@kit.ArkData';
import { hilog } from '@kit.PerformanceAnalysisKit';

const DOMAIN: number = 0x0000;
const TAG: string = 'BestScoreStore';
const STORE_NAME: string = 'harmony_jump_preferences';
const BEST_SCORE_KEY: string = 'best_score';

/**
 * Thin wrapper around HarmonyOS Preferences. The store is the only module that
 * knows about persistence, keeping the game simulation independent and testable.
 */
export class BestScoreStore {
  private context: common.UIAbilityContext;
  private store: preferences.Preferences | null = null;

  constructor(context: common.UIAbilityContext) {
    this.context = context;
  }

  async loadBestScore(): Promise<number> {
    const store = await this.getStore();
    if (store === null) {
      return 0;
    }
    try {
      const value: preferences.ValueType = await store.get(BEST_SCORE_KEY, 0);
      if (typeof value === 'number' && Number.isFinite(value)) {
        return Math.max(0, Math.floor(value));
      }
      return 0;
    } catch (error) {
      const typedError = error as BusinessError;
      hilog.error(DOMAIN, TAG, 'Failed to load best score: %{public}d %{public}s',
        typedError.code, typedError.message);
      return 0;
    }
  }

  async saveBestScore(score: number): Promise<void> {
    const safeScore = Math.max(0, Math.floor(score));
    const store = await this.getStore();
    if (store === null) {
      return;
    }
    try {
      await store.put(BEST_SCORE_KEY, safeScore);
      await store.flush();
    } catch (error) {
      const typedError = error as BusinessError;
      hilog.error(DOMAIN, TAG, 'Failed to save best score: %{public}d %{public}s',
        typedError.code, typedError.message);
    }
  }

  private async getStore(): Promise<preferences.Preferences | null> {
    if (this.store !== null) {
      return this.store;
    }
    try {
      this.store = await preferences.getPreferences(this.context, STORE_NAME);
      return this.store;
    } catch (error) {
      const typedError = error as BusinessError;
      hilog.error(DOMAIN, TAG, 'Failed to open preferences: %{public}d %{public}s',
        typedError.code, typedError.message);
      return null;
    }
  }
}
