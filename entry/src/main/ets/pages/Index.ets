import {
  HdsBarStyle,
  hdsMaterial,
  HdsNavigation,
  HdsNavigationTitleMode,
  HdsTabs,
  HdsTabsController,
  IconStyleMode,
} from '@kit.UIDesignKit';
import { SymbolGlyphModifier, window } from '@kit.ArkUI';
import { RulePage, RuleId } from './RulePage';
import { spacingText } from 'pangu_cjk';
import { SettingPage } from './SettingPage';
import { HistoryDB } from '../utils/HistoryDB';
import { PreferencesHelper } from '../utils/PreferencesHelper';
import { LimiHistory } from '../data/model/LimiHistory';
import { processLinksInText, RuleIds } from '../logic/Rule';
import {
  FirefoxRuleKeys,
  CleanUrlsRuleKeys,
  DebounceRuleKeys,
  QueryFilterRuleKeys,
  ClearUrlsRuleKeys,
  UntrackerRuleKeys,
  syncQueryStripping,
  syncCleanUrls,
  syncDebounce,
  syncQueryFilter,
  syncClearUrls,
  syncUntracker,
} from '../logic/rules/cloud/CloudRuleRepository';
import { HistoryDetailParams } from '../data/model/RouteParams';
import { ListGroupSection, NavigationItem, PreferenceGroup, PreferenceItem } from '../components/PreferenceGroup';
import { ProcessPanel } from '../components/ProcessPanel';
import { DesktopShell } from '../desktop/DesktopShell';
import { buildTitleBarOpts, getMaterialLevel, getMaterialType } from '../components/TitleBarBuilder';
import { applySheetMaterial, createTitleBarSurfaceMaterial } from '../components/ImmersiveLight';
import { computeSheetBottomPaddingVp, isWideWindowVp, windowLayout } from '../utils/ResponsiveLayout';
import { formatDate, formatTime } from '../utils/DateUtils';
import { copyToClipboard } from '../utils/ClipboardUtil';
import { saveHistoryIfEnabled } from '../utils/HistoryUtil';
import { BusinessError, deviceInfo } from '@kit.BasicServicesKit';
import { common } from '@kit.AbilityKit';
import { systemShare } from '@kit.ShareKit';
import { uniformTypeDescriptor as utd } from '@kit.ArkData';
import { scanBarcode, scanCore } from '@kit.ScanKit';
import { hilog } from '@kit.PerformanceAnalysisKit';

interface MenuItem {
  symbolGlyph: SymbolGlyphModifier;
  symbolGlyph1: SymbolGlyphModifier;
  label: string | Resource;
}

const MENU_CONFIG: MenuItem[] = [{
  symbolGlyph: new SymbolGlyphModifier($r('sys.symbol.house')),
  symbolGlyph1: new SymbolGlyphModifier($r('sys.symbol.house_fill')),
  label: $r('app.string.home'),
}, {
  symbolGlyph: new SymbolGlyphModifier($r('sys.symbol.list_bullet_square')),
  symbolGlyph1: new SymbolGlyphModifier($r('sys.symbol.list_bullet_square_fill')),
  label: $r('app.string.rule'),
}, {
  symbolGlyph: new SymbolGlyphModifier($r('sys.symbol.gearshape')),
  symbolGlyph1: new SymbolGlyphModifier($r('sys.symbol.gearshape_fill')),
  label: $r('app.string.setting'),
},];

class HistoryGroup {
  date: string = '';
  items: LimiHistory[] = [];
}

@Entry
@ComponentV2
struct Index {
  @Local currentPage: number = 0;
  @Local historyList: LimiHistory[] = [];
  @Local showInputSheet: boolean = false;
  @Local originalText: string = '';
  @Local processedText: string = '';
  @Local processedUrlList: string[] = [];
  @Local isProcessing: boolean = false;
  @Local isEmpty: boolean = false;
  @Local isNotHasUrls: boolean = false;
  @Local isError: boolean = false;
  @Local isEditing: boolean = true;
  @Local editText: string = '';
  @Local customMaterialLevel: hdsMaterial.MaterialLevel = hdsMaterial.MaterialLevel.EXQUISITE;
  @Local keyboardHeightVp: number = 0;
  @Local inputSheetType: SheetType = isWideWindowVp(windowLayout.widthVp) ? SheetType.CENTER : SheetType.BOTTOM;
  @Local anyCloudRuleEnabled: boolean = false;
  @Local isSyncing: boolean = false;
  private isFirefoxRuleEnabled: boolean = false;
  private isBraveCleanUrlsEnabled: boolean = false;
  private isBraveDebounceEnabled: boolean = false;
  private isBraveQueryFilterEnabled: boolean = false;
  private isClearUrlsEnabled: boolean = false;
  private isUntrackerEnabled: boolean = false;
  @Local cloudVersionTime: number = 0;
  @Local braveCleanUrlsVersion: string = '';
  @Local braveDebounceVersion: string = '';
  @Local braveQueryFilterVersion: string = '';
  @Local clearUrlsVersion: string = '';
  @Local untrackerVersion: string = '';
  @Local overridesRevision: number = 0;
  @Local syncErrorDetail: string = '';
  private tabController: HdsTabsController = new HdsTabsController();
  private mainWindow: window.Window | null = null;
  private onKeyboardHeightChange: (heightPx: number) => void = (heightPx: number) => {
    const nextVp = heightPx > 0 ? this.getUIContext().px2vp(heightPx) : 0;
    this.getUIContext().animateTo({ duration: 220, curve: Curve.FastOutSlowIn }, () => {
      this.keyboardHeightVp = nextVp;
    });
  };

  async aboutToAppear(): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext !== undefined) {
      const context = hostContext as common.UIAbilityContext;
      PreferencesHelper.init(context);
      await HistoryDB.init(context);
      window.getLastWindow(context).then((win: window.Window) => {
        this.mainWindow = win;
        try {
          win.on('keyboardHeightChange', this.onKeyboardHeightChange);
        } catch (err) {
          hilog.warn(0x0001, 'Index', `subscribe keyboardHeightChange failed: ${err}`);
        }
      }).catch((err: BusinessError) => {
        hilog.warn(0x0001, 'Index', `getLastWindow failed: ${err.code}`);
      });
    }
    this.isFirefoxRuleEnabled = PreferencesHelper.getBoolean(RuleIds.FIREFOX_QUERY_STRIPPING, false);
    this.isBraveCleanUrlsEnabled = PreferencesHelper.getBoolean(RuleIds.BRAVE_CLEAN_URLS, false);
    this.isBraveDebounceEnabled = PreferencesHelper.getBoolean(RuleIds.BRAVE_DEBOUNCE, false);
    this.isBraveQueryFilterEnabled = PreferencesHelper.getBoolean(RuleIds.BRAVE_QUERY_FILTER, false);
    this.isClearUrlsEnabled = PreferencesHelper.getBoolean(RuleIds.CLEAR_URLS, false);
    this.isUntrackerEnabled = PreferencesHelper.getBoolean(RuleIds.UNTRACKER, false);
    this.anyCloudRuleEnabled = this.computeAnyCloudRuleEnabled();
    this.cloudVersionTime = PreferencesHelper.getLong(FirefoxRuleKeys.QUERY_STRIPPING_LAST_MODIFIED, 0);
    this.braveCleanUrlsVersion = PreferencesHelper.getString(CleanUrlsRuleKeys.VERSION_HASH, '');
    this.braveDebounceVersion = PreferencesHelper.getString(DebounceRuleKeys.VERSION_HASH, '');
    this.braveQueryFilterVersion = PreferencesHelper.getString(QueryFilterRuleKeys.VERSION_HASH, '');
    this.clearUrlsVersion = PreferencesHelper.getString(ClearUrlsRuleKeys.VERSION_HASH, '');
    this.untrackerVersion = PreferencesHelper.getString(UntrackerRuleKeys.VERSION_HASH, '');
    HistoryDB.setDataChangedCallback(() => {
      this.loadHistory();
    });
    await this.loadHistory();
    this.customMaterialLevel = getMaterialLevel();
  }

  aboutToDisappear(): void {
    if (this.mainWindow !== null) {
      try {
        this.mainWindow.off('keyboardHeightChange', this.onKeyboardHeightChange);
      } catch (_e) {
      }
      this.mainWindow = null;
    }
  }

  async onPageShow(): Promise<void> {
    this.overridesRevision += 1;
    await this.loadHistory();
  }

  async loadHistory(): Promise<void> {
    this.historyList = await HistoryDB.getAllSortedByDatetimeDesc();
  }

  async deleteHistoryById(id: number): Promise<void> {
    if (id >= 0) {
      await HistoryDB.deleteById(id);
      await this.loadHistory();
    }
  }

  build() {
    Stack() {
      if (windowLayout.isDesktop) {
        DesktopShell({
          historyList: this.historyList,
          anyCloudRuleEnabled: this.anyCloudRuleEnabled,
          isSyncing: this.isSyncing,
          cloudVersionTime: this.cloudVersionTime,
          braveCleanUrlsVersion: this.braveCleanUrlsVersion,
          braveDebounceVersion: this.braveDebounceVersion,
          braveQueryFilterVersion: this.braveQueryFilterVersion,
          clearUrlsVersion: this.clearUrlsVersion,
          untrackerVersion: this.untrackerVersion,
          overridesRevision: this.overridesRevision,
          keyboardHeightVp: this.keyboardHeightVp,
          onOpenTextSheet: () => {
            this.openTextSheet();
          },
          onProcessDroppedText: (text: string) => {
            this.inputSheetType = isWideWindowVp(windowLayout.widthVp) ? SheetType.CENTER : SheetType.BOTTOM;
            this.isEditing = false;
            this.editText = text;
            this.originalText = text;
            this.showInputSheet = true;
            this.processInputText();
          },
          onDeleteHistory: (id: number) => {
            this.deleteHistoryById(id);
          },
          onCloudRuleEnabledChange: (id: string, value: boolean) => {
            this.onCloudRuleEnabledChange(id, value);
          },
          onSyncRules: () => {
            this.syncCloudRules();
          },
          onReloadHistory: () => {
            this.loadHistory();
          },
          onOverridesBump: () => {
            this.overridesRevision += 1;
          },
        })
      } else {
        HdsNavigation() {
      HdsTabs({ controller: this.tabController, index: this.currentPage }) {
        ForEach(MENU_CONFIG, (item: MenuItem, index: number) => {
          TabContent() {
            if (index === 0) {
              this.HomeContent()
            } else if (index === 1) {
              RulePage({
                cloudVersionTime: this.cloudVersionTime,
                braveCleanUrlsVersion: this.braveCleanUrlsVersion,
                braveDebounceVersion: this.braveDebounceVersion,
                braveQueryFilterVersion: this.braveQueryFilterVersion,
                clearUrlsVersion: this.clearUrlsVersion,
                untrackerVersion: this.untrackerVersion,
                overridesRevision: this.overridesRevision,
                onCloudRuleEnabledChange: (id: string, value: boolean) => {
                  this.onCloudRuleEnabledChange(id, value);
                }
              })
            } else {
              SettingPage({
                keyboardHeightVp: this.keyboardHeightVp,
              })
            }
          }
          .clip(false)
          .padding({ bottom: 80 })
          .tabBar(new BottomTabBarStyle({ normal: item.symbolGlyph, selected: item.symbolGlyph1 }, item.label))
        }, (item: MenuItem, index: number) => `${index}`)
      }
      .barPosition(BarPosition.End)
      .barOverlap(true)
      .animationDuration(300)
      .vertical(false)
      .barFloatingStyle({
        systemMaterialEffect: {
          materialType: getMaterialType(), materialLevel: this.customMaterialLevel,
        }, miniBar: {
          miniBarBuilder: () => this.miniBarBuilder(),
          miniBarStyle: HdsBarStyle.COLLAPSE,
          miniBarWidth: {
            smallWidth: 56,
            mediumWidth: 56,
            largeWidth: 56,
          },
        },
      })
      .onChange((index: number) => {
        this.currentPage = index;
        if (index === 0) {
          this.loadHistory();
        }
      })
      .clip(false)
    }
    .titleMode(HdsNavigationTitleMode.MINI)
    .mode(NavigationMode.Stack)
    .titleBar(buildTitleBarOpts(this.currentPage === 0 ? 'Limi' : MENU_CONFIG[this.currentPage].label,
      this.customMaterialLevel,
      this.currentPage === 1 && this.anyCloudRuleEnabled ? {
        menu: {
          value: this.isSyncing ? [] : [{
            content: {
              label: $r('app.string.sync_rules'),
              icon: $r('sys.symbol.arrow_2_circlepath'),
              type: IconStyleMode.NORMAL,
              isEnabled: !this.isSyncing,
              componentId: 'sync',
              action: () => {
                this.syncCloudRules();
              }
            }
          }]
        },
        stackBuilder: this.isSyncing ? (): void => this.SyncLoadingBuilder() : undefined,
      } : { menu: {} }))
    .hideBackButton(true)
      .width('100%')
      .height('100%')
      .backgroundColor($r('sys.color.background_secondary'))
      }
    }
    .width('100%')
    .height('100%')
    .bindSheet(this.showInputSheet, this.SheetContent(), applySheetMaterial({
      height: SheetSize.FIT_CONTENT,
      showClose: true,
      title: { title: $r('app.string.process_link') },
      onTypeDidChange: (sheetType: SheetType) => {
        this.inputSheetType = sheetType;
      },
      onDisappear: () => {
        this.showInputSheet = false;
        this.originalText = '';
        this.editText = '';
        this.processedText = '';
        this.processedUrlList = [];
        this.isEditing = true;
        this.isEmpty = false;
        this.isNotHasUrls = false;
        this.isError = false;
      },
    }))
  }

  @Builder
  SyncLoadingBuilder() {
    Row() {
      if (deviceInfo.apiAvailable('26.0.0')) {
        Row() {
          LoadingProgress()
            .width(24)
            .height(24)
            .color($r('sys.color.icon_primary'))
        }
        .width(40)
        .height(40)
        .borderRadius(20)
        .backgroundColor(Color.Transparent)
        .systemMaterial(createTitleBarSurfaceMaterial(false))
        .justifyContent(FlexAlign.Center)
        .alignItems(VerticalAlign.Center)
      } else {
        Row() {
          LoadingProgress()
            .width(24)
            .height(24)
            .color($r('sys.color.icon_primary'))
        }
        .width(40)
        .height(40)
        .borderRadius(20)
        .backgroundColor($r('sys.color.comp_background_tertiary'))
        .justifyContent(FlexAlign.Center)
        .alignItems(VerticalAlign.Center)
      }
    }
    .width('100%')
    .height(56)
    .padding({ right: windowLayout.horizontalMargin })
    .justifyContent(FlexAlign.End)
    .alignItems(VerticalAlign.Center)
    .hitTestBehavior(HitTestMode.None)
  }

  @Builder
  HomeContent() {
    if (this.historyList.length === 0) {
      Column() {
        Text($r('app.string.no_history')).fontSize(14).fontColor($r('sys.color.font_tertiary'))
      }.width('100%').height('100%').justifyContent(FlexAlign.Center).alignItems(HorizontalAlign.Center)
    } else {
      PreferenceGroup({
        sections: this.getHistorySections(),
        itemContent: (item: PreferenceItem, index: number) => {
          this.renderHistoryItem(item, index);
        },
      })
    }
  }

  @Builder
  miniBarBuilder() {
    Row() {
      SymbolGlyph($r('sys.symbol.plus')).fontSize(24).fontColor([$r('sys.color.icon_primary')])
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .alignItems(VerticalAlign.Center)
    .bindMenu([{
      value: $r('app.string.from_text'),
      symbolIcon: new SymbolGlyphModifier($r('sys.symbol.pencil_line')),
      action: () => {
        this.openTextSheet();
      }
    }, {
      value: $r('app.string.scan_qrcode'),
      symbolIcon: new SymbolGlyphModifier($r('sys.symbol.line_viewfinder')),
      action: () => {
        this.startScan();
      }
    }], {
      placement: Placement.BottomRight
    })
  }

  openTextSheet(): void {
    this.inputSheetType = isWideWindowVp(windowLayout.widthVp) ? SheetType.CENTER : SheetType.BOTTOM;
    this.isEditing = true;
    this.editText = '';
    this.originalText = '';
    this.showInputSheet = true;
  }

  async startScan(): Promise<void> {
    if (canIUse('SystemCapability.Multimedia.Scan.ScanBarcode')) {
      try {
        const hostContext = this.getUIContext().getHostContext();
        if (hostContext === undefined) {
          return;
        }
        const context = hostContext as common.UIAbilityContext;
        const options: scanBarcode.ScanOptions = {
          scanTypes: [scanCore.ScanType.QR_CODE], enableMultiMode: true, enableAlbum: true,
        };
        const scanResult = await scanBarcode.startScanForResult(context, options);
        const text = scanResult.originalValue;
        if (text.length > 0) {
          this.inputSheetType = isWideWindowVp(windowLayout.widthVp) ? SheetType.CENTER : SheetType.BOTTOM;
          this.isEditing = false;
          this.editText = text;
          this.originalText = text;
          this.showInputSheet = true;
          this.processInputText();
        }
      } catch (e) {
        const err = e as BusinessError;
        if (err.code !== 1000500002) {
          hilog.error(0x0001, '[Scan Sample]',
            `Failed to start the scanning service. Code:${err.code}, message: ${err.message}`);
        }
      }
    }
  }

  @Builder
  SheetContent() {
    Scroll() {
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
          isError: this.isError,
          showShareButton: true,
          onConfirm: (text: string) => {
            this.processInputText();
          },
          onCopy: (text: string) => {
            copyToClipboard(this.getUIContext(), text);
          },
          onShare: (text: string) => {
            this.shareText(text);
          },
        })
      }
      .width('100%')
      .padding({
        left: 16,
        right: 16,
        bottom: computeSheetBottomPaddingVp(
          this.inputSheetType === SheetType.BOTTOM,
          this.keyboardHeightVp,
          windowLayout.heightVp,
          280,
        ),
      })
    }
    .width('100%')
    .scrollBar(BarState.Off)
    .edgeEffect(EdgeEffect.Spring)
  }

  async processInputText(): Promise<void> {
    this.isProcessing = true;
    this.isEmpty = false;
    this.isError = false;
    this.isNotHasUrls = false;

    try {
      const result = await processLinksInText(this.originalText);
      this.processedText = result.processedText;
      this.processedUrlList = result.processedUrlList;
      this.isEmpty = result.isEmpty;
      this.isNotHasUrls = result.isNotHasUrls;

      if (!result.isEmpty && !result.isNotHasUrls) {
        const saved = await saveHistoryIfEnabled(this.originalText, this.processedText);
        if (saved) {
          await this.loadHistory();
        }
      }
    } catch (e) {
      this.processedText = `${e}`;
      this.isError = true;
    } finally {
      this.isProcessing = false;
    }
  }

  shareText(text: string): void {
    try {
      const shareData: systemShare.SharedData = new systemShare.SharedData({
        utd: utd.UniformDataType.TEXT, content: text
      });
      const controller: systemShare.ShareController = new systemShare.ShareController(shareData);
      const hostContext = this.getUIContext().getHostContext();
      if (hostContext === undefined) {
        return;
      }
      const context: common.UIAbilityContext = hostContext as common.UIAbilityContext;
      controller.show(context, {
        selectionMode: systemShare.SelectionMode.SINGLE, previewMode: systemShare.SharePreviewMode.DEFAULT
      }).catch((err: BusinessError) => {
        this.getUIContext().getPromptAction().showToast({ message: $r('app.string.share_failed') });
      });
    } catch (e) {
      try {
        this.getUIContext().getPromptAction().showToast({ message: $r('app.string.share_failed') });
      } catch (err) {
        console.info(`showToast failed: ${err}`);
      }
    }
  }

  getHistorySections(): ListGroupSection[] {
    const groups = this.getGroupedHistory();
    const sections: ListGroupSection[] = [];
    for (let i = 0; i < groups.length; i++) {
      sections.push(new ListGroupSection(spacingText(groups[i].date), groups[i].items,
        (item: PreferenceItem) => (item as LimiHistory).id.toString()));
    }
    return sections;
  }

  @Builder
  renderHistoryItem(item: PreferenceItem, index: number) {
    NavigationItem({
      maxLines: 3,
      title: formatTime((item as LimiHistory).datetime),
      summary: (item as LimiHistory).processedUrl,
      onNavClick: () => {
        this.openHistory(item as LimiHistory);
      },
    })
  }

  openHistory(item: LimiHistory): void {
    const params: HistoryDetailParams = {
      historyId: item.id,
      originUrl: item.originUrl,
      processedUrl: item.processedUrl,
      datetime: item.datetime,
    };
    this.getUIContext().getRouter().pushUrl({ url: 'pages/HistoryDetail', params: params })
      .catch((err: BusinessError) => {
        hilog.error(0x0001, 'Index', `pushUrl failed: ${err.code} ${err.message}`);
      });
  }

  async syncCloudRules(): Promise<void> {
    if (this.isSyncing) {
      return;
    }
    if (!this.anyCloudRuleEnabled) {
      return;
    }
    this.isSyncing = true;
    this.syncErrorDetail = '';
    try {
      if (this.isFirefoxRuleEnabled) {
        await syncQueryStripping();
        this.cloudVersionTime = PreferencesHelper.getLong(FirefoxRuleKeys.QUERY_STRIPPING_LAST_MODIFIED, 0);
      }
      if (this.isBraveCleanUrlsEnabled) {
        await syncCleanUrls();
        this.braveCleanUrlsVersion = PreferencesHelper.getString(CleanUrlsRuleKeys.VERSION_HASH, '');
      }
      if (this.isBraveDebounceEnabled) {
        await syncDebounce();
        this.braveDebounceVersion = PreferencesHelper.getString(DebounceRuleKeys.VERSION_HASH, '');
      }
      if (this.isBraveQueryFilterEnabled) {
        await syncQueryFilter();
        this.braveQueryFilterVersion = PreferencesHelper.getString(QueryFilterRuleKeys.VERSION_HASH, '');
      }
      if (this.isClearUrlsEnabled) {
        await syncClearUrls();
        this.clearUrlsVersion = PreferencesHelper.getString(ClearUrlsRuleKeys.VERSION_HASH, '');
      }
      if (this.isUntrackerEnabled) {
        await syncUntracker();
        this.untrackerVersion = PreferencesHelper.getString(UntrackerRuleKeys.VERSION_HASH, '');
      }
    } catch (e) {
      const err = e as BusinessError;
      this.syncErrorDetail = err.message ?? '';
      this.showSyncErrorDialog();
    } finally {
      this.isSyncing = false;
    }
  }

  onCloudRuleEnabledChange(id: string, value: boolean): void {
    switch (id) {
      case RuleId.FIREFOX_QUERY_STRIPPING:
        this.isFirefoxRuleEnabled = value;
        break;
      case RuleId.BRAVE_CLEAN_URLS:
        this.isBraveCleanUrlsEnabled = value;
        break;
      case RuleId.BRAVE_DEBOUNCE:
        this.isBraveDebounceEnabled = value;
        break;
      case RuleId.BRAVE_QUERY_FILTER:
        this.isBraveQueryFilterEnabled = value;
        break;
      case RuleId.CLEAR_URLS:
        this.isClearUrlsEnabled = value;
        break;
      case RuleId.UNTRACKER:
        this.isUntrackerEnabled = value;
        break;
      default:
        break;
    }
    const nextAny = this.computeAnyCloudRuleEnabled();
    if (nextAny !== this.anyCloudRuleEnabled) {
      this.anyCloudRuleEnabled = nextAny;
    }
  }

  private computeAnyCloudRuleEnabled(): boolean {
    return this.isFirefoxRuleEnabled || this.isBraveCleanUrlsEnabled ||
      this.isBraveDebounceEnabled || this.isBraveQueryFilterEnabled ||
      this.isClearUrlsEnabled || this.isUntrackerEnabled;
  }

  showSyncErrorDialog(): void {
    try {
      const message = this.syncErrorDetail.length > 0
        ? this.syncErrorDetail
        : $r('app.string.sync_rules_failed_message');
      this.getUIContext().getPromptAction().showDialog({
        title: $r('app.string.sync_rules_failed_title'),
        message: message,
        buttons: [{ text: $r('app.string.confirm'), color: $r('sys.color.brand') }]
      }).catch((err: BusinessError) => {
        hilog.error(0x0001, 'Index', `showDialog failed: ${err.code} ${err.message}`);
      });
    } catch (e) {
      hilog.error(0x0001, 'Index', `showDialog failed: ${e}`);
    }
  }

  getGroupedHistory(): HistoryGroup[] {
    const groupMap: Record<string, LimiHistory[]> = {};
    const dateOrder: string[] = [];
    for (let i = 0; i < this.historyList.length; i++) {
      const item = this.historyList[i];
      const date = formatDate(item.datetime);
      if (groupMap[date] === undefined) {
        groupMap[date] = [];
        dateOrder.push(date);
      }
      groupMap[date].push(item);
    }
    const groups: HistoryGroup[] = [];
    for (let i = 0; i < dateOrder.length; i++) {
      const g = new HistoryGroup();
      g.date = dateOrder[i];
      g.items = groupMap[dateOrder[i]];
      groups.push(g);
    }
    return groups;
  }
}
