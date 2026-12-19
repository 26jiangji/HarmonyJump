import { AbilityConstant, UIAbility, Want } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { window } from '@kit.ArkUI';

const DOMAIN: number = 0x0000;
const TAG: string = 'HarmonyJump';

export default class EntryAbility extends UIAbility {
  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    hilog.info(DOMAIN, TAG, 'Ability onCreate');
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    this.enterImmersiveMode(windowStage);

    windowStage.loadContent('pages/Index').then(() => {
      hilog.info(DOMAIN, TAG, 'Main page loaded');
    }).catch((error: BusinessError) => {
      hilog.error(DOMAIN, TAG, 'Failed to load page: %{public}d %{public}s',
        error.code, error.message);
    });
  }

  onWindowStageDestroy(): void {
    hilog.info(DOMAIN, TAG, 'Ability onWindowStageDestroy');
  }

  private enterImmersiveMode(windowStage: window.WindowStage): void {
    try {
      const mainWindow: window.Window = windowStage.getMainWindowSync();
      mainWindow.setWindowLayoutFullScreen(true).catch((error: BusinessError) => {
        hilog.warn(DOMAIN, TAG, 'Full screen unavailable: %{public}d', error.code);
      });
      mainWindow.setWindowSystemBarEnable([]).catch((error: BusinessError) => {
        hilog.warn(DOMAIN, TAG, 'System bar hiding unavailable: %{public}d', error.code);
      });
      mainWindow.setWindowKeepScreenOn(true).catch((error: BusinessError) => {
        hilog.warn(DOMAIN, TAG, 'Keep screen on unavailable: %{public}d', error.code);
      });
    } catch (error) {
      const typedError = error as BusinessError;
      hilog.warn(DOMAIN, TAG, 'Window configuration skipped: %{public}d', typedError.code);
    }
  }
}
