import { common } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { ensureUrlScheme } from '../logic/Rule';

export function openUrlInBrowser(uiContext: UIContext, rawUrl: string): void {
  const trimmed = rawUrl.trim();
  if (trimmed.length === 0) {
    return;
  }
  try {
    const hostContext = uiContext.getHostContext();
    if (hostContext === undefined) {
      return;
    }
    const context = hostContext as common.UIAbilityContext;
    context.startAbility({
      action: 'ohos.want.action.viewData',
      uri: ensureUrlScheme(trimmed),
    }).catch((err: BusinessError) => {
      hilog.error(0x0001, 'BrowserUtil', `openUrlInBrowser failed: code=${err.code}, message=${err.message}`);
    });
  } catch (e) {
    const err = e as BusinessError;
    hilog.error(0x0001, 'BrowserUtil', `openUrlInBrowser failed: code=${err.code}, message=${err.message}`);
  }
}
