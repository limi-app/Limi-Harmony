import { RuleIds } from '../logic/Rule';
import { PreferencesHelper } from '../utils/PreferencesHelper';
import { ListGroupSection, NavigationItem, PreferenceGroup, PreferenceItem, SwitchItem } from '../components/PreferenceGroup';
import { ActionButton } from '../components/ActionButton';
import { applySheetMaterial } from '../components/ImmersiveLight';
import { computeSheetBottomPaddingVp, isWideWindowVp, windowLayout } from '../utils/ResponsiveLayout';
import { bundleManager, common } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import 'osslibraries_ui/src/main/ets/pages/OSSLibrariesLicensePage';

export enum SettingKind {
  INCOGNITO = 'incognito',
  GITHUB_TOKEN = 'github_token',
  ABOUT_LIMI = 'about_limi',
  SOURCE_REPO = 'source_repo',
  OPEN_SOURCE_LICENSE = 'open_source_license',
}

const SOURCE_REPO_URL: string = 'https://github.com/limi-app/Limi-Harmony';

export interface SettingItem extends PreferenceItem {
  kind: SettingKind;
}

@ComponentV2
export struct SettingPage {
  @Local incognitoModeEnabled: boolean = false;
  @Local hasGitHubToken: boolean = false;
  @Local showTokenSheet: boolean = false;
  @Local tokenDraft: string = '';
  @Local appVersion: string = '';
  @Local tokenSheetType: SheetType = isWideWindowVp(windowLayout.widthVp) ? SheetType.CENTER : SheetType.BOTTOM;
  @Param keyboardHeightVp: number = 0;

  async aboutToAppear(): Promise<void> {
    this.incognitoModeEnabled = PreferencesHelper.getBoolean(RuleIds.INCOGNITO_MODE, false);
    this.hasGitHubToken = PreferencesHelper.getString(RuleIds.GITHUB_TOKEN, '').trim().length > 0;
    const bundleInfo = await bundleManager.getBundleInfoForSelf(bundleManager.BundleFlag.GET_BUNDLE_INFO_DEFAULT);
    this.appVersion = `v${bundleInfo.versionName} (${bundleInfo.versionCode})`;
  }

  getSettingSections(): ListGroupSection[] {
    const generalItems: SettingItem[] = [
      { kind: SettingKind.INCOGNITO },
      { kind: SettingKind.GITHUB_TOKEN },
    ];
    const aboutItems: SettingItem[] = [
      { kind: SettingKind.ABOUT_LIMI },
      { kind: SettingKind.SOURCE_REPO },
      { kind: SettingKind.OPEN_SOURCE_LICENSE },
    ];
    return [
      new ListGroupSection($r('app.string.general'), generalItems),
      new ListGroupSection($r('app.string.about'), aboutItems),
    ];
  }

  @Builder
  renderSettingItem(item: PreferenceItem, index: number) {
    if ((item as SettingItem).kind === SettingKind.INCOGNITO) {
      SwitchItem({
        title: $r('app.string.incognito_mode'),
        summary: $r('app.string.incognito_mode_desc'),
        checked: this.incognitoModeEnabled,
        onChange: (value: boolean) => {
          this.incognitoModeEnabled = value;
          PreferencesHelper.setBoolean(RuleIds.INCOGNITO_MODE, value);
        },
      })
    } else if ((item as SettingItem).kind === SettingKind.GITHUB_TOKEN) {
      NavigationItem({
        title: $r('app.string.github_token'),
        summary: $r('app.string.github_token_desc'),
        valueText: this.hasGitHubToken
          ? $r('app.string.github_token_configured')
          : $r('app.string.github_token_not_configured'),
        onNavClick: () => {
          this.tokenSheetType = isWideWindowVp(windowLayout.widthVp) ? SheetType.CENTER : SheetType.BOTTOM;
          this.tokenDraft = PreferencesHelper.getString(RuleIds.GITHUB_TOKEN, '');
          this.showTokenSheet = true;
        },
      })
    } else if ((item as SettingItem).kind === SettingKind.ABOUT_LIMI) {
      NavigationItem({
        title: $r('app.string.about_limi'),
        summary: $r('app.string.about_limi_version', this.appVersion),
        showArrow: false,
        onNavClick: () => {
        },
      })
    } else if ((item as SettingItem).kind === SettingKind.SOURCE_REPO) {
      NavigationItem({
        title: $r('app.string.open_source_repo'),
        summary: SOURCE_REPO_URL,
        onNavClick: () => {
          this.openSourceRepo();
        },
      })
    } else if ((item as SettingItem).kind === SettingKind.OPEN_SOURCE_LICENSE) {
      NavigationItem({
        title: $r('app.string.open_source_license'),
        onNavClick: () => {
          this.openOpenSourceLicense();
        },
      })
    }
  }

  @Builder
  GitHubTokenSheet() {
    Scroll() {
      Column({ space: 12 }) {
        Text($r('app.string.github_token_dialog_hint'))
          .fontSize(13)
          .fontColor($r('sys.color.font_secondary'))
          .width('100%')

        TextInput({ text: this.tokenDraft, placeholder: $r('app.string.github_token_placeholder') })
          .type(InputType.Password)
          .width('100%')
          .borderRadius(16)
          .backgroundColor($r('sys.color.comp_background_tertiary'))
          .onChange((value: string) => {
            this.tokenDraft = value;
          })

        Row({ space: 8 }) {
          ActionButton({
            icon: $r('sys.symbol.trash'),
            label: $r('app.string.clear'),
            styleMode: ButtonStyleMode.NORMAL,
            isEnabled: this.hasGitHubToken || this.tokenDraft.trim().length > 0,
            onButtonClick: () => {
              this.tokenDraft = '';
              PreferencesHelper.setString(RuleIds.GITHUB_TOKEN, '');
              this.hasGitHubToken = false;
              this.showTokenSheet = false;
            },
          })

          ActionButton({
            icon: $r('sys.symbol.checkmark'),
            label: $r('app.string.confirm'),
            styleMode: ButtonStyleMode.EMPHASIZED,
            isEnabled: true,
            onButtonClick: () => {
              const trimmed = this.tokenDraft.trim();
              PreferencesHelper.setString(RuleIds.GITHUB_TOKEN, trimmed);
              this.hasGitHubToken = trimmed.length > 0;
              this.showTokenSheet = false;
            },
          })
        }.width('100%')
      }
      .width('100%')
      .padding({
        left: 16,
        right: 16,
        bottom: computeSheetBottomPaddingVp(
          this.tokenSheetType === SheetType.BOTTOM,
          this.keyboardHeightVp,
          windowLayout.heightVp,
          230,
        ),
      })
    }
    .width('100%')
    .scrollBar(BarState.Off)
    .edgeEffect(EdgeEffect.Spring)
  }

  build() {
    Column() {
      PreferenceGroup({
        sections: this.getSettingSections(),
        itemContent: (item: PreferenceItem, index: number) => {
          this.renderSettingItem(item, index);
        },
      })
    }
    .width('100%')
    .height('100%')
    .bindSheet(this.showTokenSheet, this.GitHubTokenSheet(), applySheetMaterial({
      height: SheetSize.FIT_CONTENT,
      showClose: true,
      title: { title: $r('app.string.github_token') },
      onTypeDidChange: (sheetType: SheetType) => {
        this.tokenSheetType = sheetType;
      },
      onDisappear: () => {
        this.showTokenSheet = false;
      },
    }))
  }

  openSourceRepo(): void {
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      context.startAbility({
        action: 'ohos.want.action.viewData',
        uri: SOURCE_REPO_URL,
      }).catch((err: BusinessError) => {
        hilog.error(0x0001, 'SettingPage', `openSourceRepo failed: code=${err.code}, message=${err.message}`);
      });
    } catch (e) {
      const err = e as BusinessError;
      hilog.error(0x0001, 'SettingPage', `openSourceRepo failed: code=${err.code}, message=${err.message}`);
    }
  }

  openOpenSourceLicense(): void {
    try {
      this.getUIContext().getRouter().pushNamedRoute({ name: 'OSSLibrariesLicensePage' })
        .catch((err: BusinessError) => {
          hilog.error(0x0001, 'SettingPage', `openOpenSourceLicense failed: code=${err.code}, message=${err.message}`);
        });
    } catch (e) {
      const err = e as BusinessError;
      hilog.error(0x0001, 'SettingPage', `openOpenSourceLicense failed: code=${err.code}, message=${err.message}`);
    }
  }
}
