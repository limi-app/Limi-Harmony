import { AbilityConstant, ConfigurationConstant, UIAbility, Want } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { display, window } from '@kit.ArkUI';
import { PreferencesHelper } from '../utils/PreferencesHelper';
import { HistoryDB } from '../utils/HistoryDB';
import {
  DESKTOP_TITLE_BAR_HEIGHT_VP,
  isDesktopDevice,
  windowLayout,
} from '../utils/ResponsiveLayout';

const DOMAIN = 0x0000;

export default class EntryAbility extends UIAbility {
  private mainWindow: window.Window | null = null;
  private onWindowSizeChange: (size: window.Size) => void = (size: window.Size) => {
    this.updateWindowLayout(size.width, size.height);
  };
  private onTitleButtonRectChange: (rect: window.TitleButtonRect) => void = (rect: window.TitleButtonRect) => {
    windowLayout.updateTitleButtonRect(rect.right, rect.width);
  };

  private updateWindowLayout(widthPx: number, heightPx: number): void {
    try {
      const density = display.getDefaultDisplaySync().densityPixels;
      windowLayout.updateFromPx(widthPx, heightPx, density);
    } catch (err) {
      hilog.warn(DOMAIN, 'EntryAbility', `updateWindowLayout failed: ${err}`);
    }
  }

  private configureDesktopWindow(win: window.Window): void {
    if (!isDesktopDevice()) {
      return;
    }
    try {
      win.setWindowBackgroundColor('#00000000');
    } catch (err) {
      hilog.warn(DOMAIN, 'EntryAbility', `setWindowBackgroundColor failed: ${err}`);
    }
    try {
      win.setWindowDecorVisible(false);
    } catch (err) {
      hilog.warn(DOMAIN, 'EntryAbility', `setWindowDecorVisible failed: ${err}`);
    }
    try {
      win.setWindowDecorHeight(DESKTOP_TITLE_BAR_HEIGHT_VP);
    } catch (err) {
      hilog.warn(DOMAIN, 'EntryAbility', `setWindowDecorHeight failed: ${err}`);
    }
    try {
      win.setWindowTitleMoveEnabled(true);
    } catch (err) {
      hilog.warn(DOMAIN, 'EntryAbility', `setWindowTitleMoveEnabled failed: ${err}`);
    }
    try {
      const rect = win.getTitleButtonRect();
      windowLayout.updateTitleButtonRect(rect.right, rect.width);
    } catch (err) {
      hilog.warn(DOMAIN, 'EntryAbility', `getTitleButtonRect failed: ${err}`);
    }
    try {
      win.on('windowTitleButtonRectChange', this.onTitleButtonRectChange);
    } catch (err) {
      hilog.warn(DOMAIN, 'EntryAbility', `subscribe windowTitleButtonRectChange failed: ${err}`);
    }
  }

  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    try {
      this.context.getApplicationContext().setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET);
    } catch (err) {
      hilog.error(DOMAIN, 'testTag', 'Failed to set colorMode. Cause: %{public}s', JSON.stringify(err));
    }

    PreferencesHelper.init(this.context);
    HistoryDB.init(this.context);

    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onCreate');
  }

  onDestroy(): void {
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onDestroy');
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    try {
      const win = windowStage.getMainWindowSync();
      this.mainWindow = win;
      const props = win.getWindowProperties();
      this.updateWindowLayout(props.windowRect.width, props.windowRect.height);
      win.on('windowSizeChange', this.onWindowSizeChange);
    } catch (err) {
      hilog.warn(DOMAIN, 'EntryAbility', `init windowSizeChange failed: ${err}`);
    }
    windowStage.loadContent('pages/Index', (err) => {
      if (err.code) {
        hilog.error(DOMAIN, 'testTag', 'Failed to load the content. Cause: %{public}s', JSON.stringify(err));
        return;
      }
      if (this.mainWindow !== null) {
        this.configureDesktopWindow(this.mainWindow);
      }
      hilog.info(DOMAIN, 'testTag', 'Succeeded in loading the content.');
    });
  }

  onWindowStageDestroy(): void {
    if (this.mainWindow !== null) {
      try {
        this.mainWindow.off('windowSizeChange', this.onWindowSizeChange);
      } catch (_e) {
      }
      if (isDesktopDevice()) {
        try {
          this.mainWindow.off('windowTitleButtonRectChange', this.onTitleButtonRectChange);
        } catch (_e) {
        }
      }
      this.mainWindow = null;
    }
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onWindowStageDestroy');
  }

  onForeground(): void {
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onForeground');
  }

  onBackground(): void {
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onBackground');
  }
}
