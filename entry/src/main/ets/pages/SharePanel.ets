import { processLinksInText } from '../logic/Rule';
import { UIExtensionContentSession } from '@kit.AbilityKit';
import { uiExtension, window } from '@kit.ArkUI';
import { hdsMaterial, HdsNavigation, HdsNavigationTitleMode } from '@kit.UIDesignKit';
import { ProcessPanel } from '../components/ProcessPanel';
import { buildTitleBarOpts, getMaterialLevel } from '../components/TitleBarBuilder';
import { copyToClipboard } from '../utils/ClipboardUtil';
import { saveHistoryIfEnabled } from '../utils/HistoryUtil';
import { hilog } from '@kit.PerformanceAnalysisKit';

const TAG: string = 'SharePanel';

@Entry
@ComponentV2
struct SharePanelPage {
  @Local originalText: string = '';
  @Local processedText: string = '';
  @Local processedUrlList: string[] = [];
  @Local isProcessing: boolean = false;
  @Local isEditing: boolean = true;
  @Local editText: string = '';
  @Local isEmpty: boolean = false;
  @Local isNotHasUrls: boolean = false;
  @Local isNoQrCodeFound: boolean = false;
  @Local isError: boolean = false;
  @Local keyboardHeightVp: number = 0;
  @Local customMaterialLevel: hdsMaterial.MaterialLevel = hdsMaterial.MaterialLevel.EXQUISITE;
  private session: UIExtensionContentSession | null = null;
  private windowProxy: uiExtension.WindowProxy | null = null;
  private panelScroller: Scroller = new Scroller();
  private onAvoidAreaChange: (info: uiExtension.AvoidAreaInfo) => void = (info: uiExtension.AvoidAreaInfo) => {
    if (info.type === window.AvoidAreaType.TYPE_KEYBOARD) {
      const nextVp = info.area.bottomRect.height > 0
        ? this.getUIContext().px2vp(info.area.bottomRect.height)
        : 0;
      this.getUIContext().animateTo({ duration: 220, curve: Curve.FastOutSlowIn }, () => {
        this.keyboardHeightVp = nextVp;
      });
    }
  };

  aboutToAppear(): void {
    const sharedStorage = this.getUIContext().getSharedLocalStorage();
    const shareText = sharedStorage?.get<string>('shareText') ?? AppStorage.get<string>('shareText') ?? '';
    const noQrFound = sharedStorage?.get<boolean>('shareNoQrFound') ??
      AppStorage.get<boolean>('shareNoQrFound') ?? false;
    const sessionObj = sharedStorage?.get<UIExtensionContentSession>('session') ??
      AppStorage.get<UIExtensionContentSession>('session');
    if (sessionObj !== undefined && sessionObj !== null) {
      this.session = sessionObj;
      this.bindKeyboardAvoidance(sessionObj);
    }
    if (noQrFound) {
      this.isEditing = false;
      this.isNoQrCodeFound = true;
    } else if (shareText.length > 0) {
      this.originalText = shareText;
      this.editText = shareText;
      this.isEditing = false;
      this.processText(shareText);
    }
    this.customMaterialLevel = getMaterialLevel();
  }

  aboutToDisappear(): void {
    if (this.windowProxy !== null) {
      try {
        this.windowProxy.off('avoidAreaChange', this.onAvoidAreaChange);
      } catch (_e) {
      }
      this.windowProxy = null;
    }
  }

  private bindKeyboardAvoidance(session: UIExtensionContentSession): void {
    try {
      const proxy = session.getUIExtensionWindowProxy();
      this.windowProxy = proxy;
      const kbArea = proxy.getWindowAvoidArea(window.AvoidAreaType.TYPE_KEYBOARD);
      if (kbArea.bottomRect.height > 0) {
        this.keyboardHeightVp = this.getUIContext().px2vp(kbArea.bottomRect.height);
      }
      proxy.on('avoidAreaChange', this.onAvoidAreaChange);
    } catch (e) {
      hilog.warn(0x0000, TAG, `bindKeyboardAvoidance failed: ${e}`);
    }
  }

  async processText(text: string): Promise<void> {
    this.isProcessing = true;
    this.isEmpty = false;
    this.isError = false;
    this.isNotHasUrls = false;
    this.isNoQrCodeFound = false;

    try {
      const result = await processLinksInText(text);
      this.processedText = result.processedText;
      this.processedUrlList = result.processedUrlList;
      this.isEmpty = result.isEmpty;
      this.isNotHasUrls = result.isNotHasUrls;

      if (!result.isEmpty && !result.isNotHasUrls) {
        await saveHistoryIfEnabled(this.originalText, this.processedText);
      }
    } catch (e) {
      this.processedText = `${e}`;
      this.isError = true;
    } finally {
      this.isProcessing = false;
    }
  }

  closeSession(): void {
    AppStorage.setOrCreate('shareText', '');
    AppStorage.setOrCreate('shareNoQrFound', false);
    AppStorage.setOrCreate('session', null);
    if (this.session !== null) {
      this.session.terminateSelf().catch((err: Error) => {
        hilog.error(0x0000, TAG, `terminateSelf failed: ${err}`);
      });
    }
  }

  build() {
    HdsNavigation() {
      Scroll(this.panelScroller) {
        Column() {
          ProcessPanel({
            isEditing: this.isEditing,
            onIsEditingChange: (v: boolean) => {
              this.isEditing = v;
            },
            editText: this.editText,
            onEditTextChange: (v: string) => {
              this.editText = v;
            },
            originalText: this.originalText,
            onOriginalTextChange: (v: string) => {
              this.originalText = v;
            },
            processedText: this.processedText,
            processedUrlList: this.processedUrlList,
            isProcessing: this.isProcessing,
            isEmpty: this.isEmpty,
            isNotHasUrls: this.isNotHasUrls,
            isNoQrCodeFound: this.isNoQrCodeFound,
            isError: this.isError,
            showShareButton: false,
            onConfirm: (text: string) => {
              this.processText(text);
            },
            onCopy: (text: string) => {
              copyToClipboard(this.getUIContext(), text);
            },
          })
        }
        .width('100%')
        .padding({
          top: 8,
          left: 16,
          right: 16,
          bottom: this.keyboardHeightVp > 0 ? this.keyboardHeightVp + 16 : 24,
        })
      }
      .width('100%')
      .height('100%')
      .align(Alignment.TopStart)
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring)
      .clip(false)
    }
    .bindToScrollable([this.panelScroller])
    .backgroundColor($r('sys.color.background_secondary'))
    .titleMode(HdsNavigationTitleMode.MINI)
    .mode(NavigationMode.Stack)
    .titleBar(buildTitleBarOpts($r('app.string.EntryAbility_label'), this.customMaterialLevel, {
      backIcon: {
        action: (): void => {
          this.closeSession();
        }
      }
    }))
    .hideTitleBar(false)
  }
}
