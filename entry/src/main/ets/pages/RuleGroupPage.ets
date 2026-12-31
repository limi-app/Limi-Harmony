import {
  BottomBuilderParams,
  BottomBuilderShowType,
  hdsMaterial,
  HdsNavigation,
  HdsNavigationTitleMode,
  IconStyleMode,
} from '@kit.UIDesignKit';
import { ComponentContent } from '@kit.ArkUI';
import { deviceInfo } from '@kit.BasicServicesKit';
import { RuleGroupParams } from '../data/model/RouteParams';
import { IrPreferenceKeys, LimiIrEngine } from '../ir/LimiIrEngine';
import {
  IrRuleGroupInfo,
  IrSourceId,
  RuleOverrides,
  RuleOverridesHelper,
} from '../ir/LimiIrModel';
import { PreferencesHelper } from '../utils/PreferencesHelper';
import { SwitchItem } from '../components/PreferenceGroup';
import { buildTitleBarOpts, getMaterialLevel } from '../components/TitleBarBuilder';
import { createTitleBarSearchMaterial } from '../components/ImmersiveLight';
import { windowLayout } from '../utils/ResponsiveLayout';

class SearchBarParams {
  placeholder: Resource;
  onQueryChange: (value: string) => void;

  constructor(placeholder: Resource, onQueryChange: (value: string) => void) {
    this.placeholder = placeholder;
    this.onQueryChange = onQueryChange;
  }
}

@ComponentV2
struct TitleBarSearchContent {
  @Param placeholder: Resource = $r('app.string.rule_groups_search_placeholder');
  @Event onQueryChange: (value: string) => void = () => {
  };
  @Local query: string = '';

  build() {
    Column() {
      if (deviceInfo.apiAvailable('26.0.0')) {
        Search({
          value: this.query,
          placeholder: this.placeholder,
        })
          .width('100%')
          .height(40)
          .backgroundColor(Color.Transparent)
          .systemMaterial(createTitleBarSearchMaterial())
          .onChange((value: string) => {
            this.query = value;
            this.onQueryChange(value);
          })
      } else {
        Search({
          value: this.query,
          placeholder: this.placeholder,
        })
          .width('100%')
          .height(40)
          .backgroundColor($r('sys.color.comp_background_tertiary'))
          .onChange((value: string) => {
            this.query = value;
            this.onQueryChange(value);
          })
      }
    }
    .width('100%')
    .height(56)
    .padding({ left: windowLayout.horizontalMargin, right: windowLayout.horizontalMargin })
    .justifyContent(FlexAlign.Center)
  }
}

@Builder
function buildTitleBarSearch(params: SearchBarParams): void {
  TitleBarSearchContent({
    placeholder: params.placeholder,
    onQueryChange: params.onQueryChange,
  })
}

class RuleGroupDataSource implements IDataSource {
  private items: IrRuleGroupInfo[] = [];
  private listeners: DataChangeListener[] = [];

  totalCount(): number {
    return this.items.length;
  }

  getData(index: number): IrRuleGroupInfo {
    return this.items[index];
  }

  registerDataChangeListener(listener: DataChangeListener): void {
    if (this.listeners.indexOf(listener) < 0) {
      this.listeners.push(listener);
    }
  }

  unregisterDataChangeListener(listener: DataChangeListener): void {
    const idx = this.listeners.indexOf(listener);
    if (idx >= 0) {
      this.listeners.splice(idx, 1);
    }
  }

  replaceAll(nextItems: IrRuleGroupInfo[]): void {
    this.items = nextItems;
    for (let i = 0; i < this.listeners.length; i++) {
      this.listeners[i].onDataReloaded();
    }
  }
}

@Entry
@ComponentV2
struct RuleGroupPage {
  @Local sourceId: string = IrSourceId.CLEAR_URLS;
  @Local allGroups: IrRuleGroupInfo[] = [];
  @Local filteredCount: number = 0;
  @Local searchQuery: string = '';
  @Local overrides: RuleOverrides = RuleOverridesHelper.empty();
  @Local customMaterialLevel: hdsMaterial.MaterialLevel = hdsMaterial.MaterialLevel.EXQUISITE;
  private dataSource: RuleGroupDataSource = new RuleGroupDataSource();
  private listScroller: Scroller = new Scroller();
  private searchBarComponent: ComponentContent<SearchBarParams> | undefined = undefined;

  aboutToAppear(): void {
    const params = this.getUIContext().getRouter().getParams() as RuleGroupParams;
    if (params !== null && params !== undefined && typeof params.sourceId === 'string' && params.sourceId.length > 0) {
      this.sourceId = params.sourceId;
    }
    this.customMaterialLevel = getMaterialLevel();
    this.searchBarComponent = new ComponentContent<SearchBarParams>(
      this.getUIContext(),
      wrapBuilder(buildTitleBarSearch),
      new SearchBarParams(
        $r('app.string.rule_groups_search_in_source', this.getSourceTitleText()),
        (value: string) => {
          this.searchQuery = value;
          this.applyFilter();
        },
      ),
    );
    this.loadGroups();
  }

  aboutToDisappear(): void {
    if (this.searchBarComponent !== undefined) {
      this.searchBarComponent.dispose();
      this.searchBarComponent = undefined;
    }
  }

  @Builder
  emptyBottomBuilder(): void {
  }

  private buildSearchBottomBuilder(): BottomBuilderParams | undefined {
    if (this.allGroups.length === 0 || this.searchBarComponent === undefined) {
      return undefined;
    }
    const bottomParams: BottomBuilderParams = {
      builder: (): void => this.emptyBottomBuilder(),
      builderComponent: this.searchBarComponent,
      height: 56,
      showType: BottomBuilderShowType.DIRECTLY_SHOW,
    };
    return bottomParams;
  }

  loadGroups(): void {
    this.overrides = LimiIrEngine.loadRuleOverrides();
    if (this.sourceId === IrSourceId.CLEAR_URLS) {
      const raw = PreferencesHelper.getString(IrPreferenceKeys.CLEAR_URLS_RULES, '');
      this.allGroups = LimiIrEngine.clearUrlsGroups(raw);
    } else if (this.sourceId === IrSourceId.UNTRACKER) {
      const raw = PreferencesHelper.getString(IrPreferenceKeys.UNTRACKER_RULES, '');
      this.allGroups = LimiIrEngine.untrackerGroups(raw);
    } else {
      this.allGroups = [];
    }
    this.applyFilter();
  }

  applyFilter(): void {
    const keyword = this.searchQuery.trim().toLowerCase();
    if (keyword.length === 0) {
      this.filteredCount = this.allGroups.length;
      this.dataSource.replaceAll(this.allGroups);
      return;
    }
    const matched: IrRuleGroupInfo[] = [];
    for (let i = 0; i < this.allGroups.length; i++) {
      const group = this.allGroups[i];
      if (group.name.toLowerCase().indexOf(keyword) >= 0 ||
        group.groupKey.toLowerCase().indexOf(keyword) >= 0 ||
        group.description.toLowerCase().indexOf(keyword) >= 0) {
        matched.push(group);
      }
    }
    this.filteredCount = matched.length;
    this.dataSource.replaceAll(matched);
    if (matched.length > 0) {
      this.listScroller.scrollToIndex(0);
    }
  }

  getPageTitle(): Resource {
    if (this.sourceId === IrSourceId.UNTRACKER) {
      return $r('app.string.untracker_rule');
    }
    return $r('app.string.clear_urls_rule');
  }

  getSourceTitleText(): string {
    try {
      const hostContext = this.getUIContext().getHostContext();
      if (hostContext !== undefined) {
        return hostContext.resourceManager.getStringSync(this.getPageTitle().id);
      }
    } catch (_e) {
    }
    return this.sourceId === IrSourceId.UNTRACKER ? 'Untracker App' : 'ClearURLs.xyz';
  }

  isGroupEnabled(group: IrRuleGroupInfo): boolean {
    if (!group.supported) {
      return false;
    }
    return RuleOverridesHelper.isGroupEnabled(
      this.overrides,
      group.sourceId,
      group.groupKey,
      group.defaultEnabled,
    );
  }

  countEnabledSupportedGroups(): number {
    let count = 0;
    for (let i = 0; i < this.allGroups.length; i++) {
      if (this.isGroupEnabled(this.allGroups[i])) {
        count += 1;
      }
    }
    return count;
  }

  countSupportedGroups(): number {
    let count = 0;
    for (let i = 0; i < this.allGroups.length; i++) {
      if (this.allGroups[i].supported) {
        count += 1;
      }
    }
    return count;
  }

  toggleGroup(group: IrRuleGroupInfo, enabled: boolean): void {
    if (!group.supported) {
      return;
    }
    const next = RuleOverridesHelper.withGroupEnabled(
      this.overrides,
      group.sourceId,
      group.groupKey,
      group.defaultEnabled,
      enabled,
    );
    this.overrides = next;
    LimiIrEngine.saveRuleOverrides(next);
  }

  setAllGroups(enabled: boolean): void {
    const next = RuleOverridesHelper.setAllGroupsForSource(this.overrides, this.allGroups, enabled);
    this.overrides = next;
    LimiIrEngine.saveRuleOverrides(next);
  }

  resetDefault(): void {
    const next = RuleOverridesHelper.resetSource(this.overrides, this.sourceId);
    this.overrides = next;
    LimiIrEngine.saveRuleOverrides(next);
  }

  buildGroupSummary(group: IrRuleGroupInfo): string | Resource {
    if (!group.supported) {
      return $r('app.string.rule_group_unsupported');
    }
    const desc = group.description.trim();
    if (desc.length > 0) {
      try {
        const hostContext = this.getUIContext().getHostContext();
        if (hostContext !== undefined) {
          const countText = hostContext.resourceManager.getStringSync(
            $r('app.string.rule_group_rule_count').id,
            group.ruleCount,
          );
          return `${desc} · ${countText}`;
        }
      } catch (_e) {
      }
      return desc;
    }
    return $r('app.string.rule_group_rule_count', group.ruleCount);
  }

  build() {
    HdsNavigation() {
      List({ space: 12, scroller: this.listScroller }) {
        if (this.allGroups.length === 0 || this.filteredCount === 0) {
          ListItem() {
            Column() {
              Text($r('app.string.rule_groups_empty'))
                .fontSize(14)
                .fontColor($r('sys.color.font_secondary'))
                .textAlign(TextAlign.Center)
            }
            .width('100%')
            .padding({ top: 64, bottom: 64, left: 24, right: 24 })
            .justifyContent(FlexAlign.Center)
          }
        } else {
          ListItem() {
            Text($r('app.string.rule_groups_enabled_summary',
              this.countEnabledSupportedGroups(),
              this.countSupportedGroups()))
              .fontSize(14)
              .fontColor($r('sys.color.font_secondary'))
              .fontWeight(FontWeight.Medium)
              .margin({ left: 14, top: 8 })
          }

          ListItemGroup() {
            LazyForEach(this.dataSource, (group: IrRuleGroupInfo) => {
              ListItem() {
                SwitchItem({
                  title: group.name.length > 0 ? group.name : group.groupKey,
                  summary: this.buildGroupSummary(group),
                  maxLines: 2,
                  checked: this.isGroupEnabled(group),
                  isEnabled: group.supported,
                  onChange: (value: boolean) => {
                    this.toggleGroup(group, value);
                  },
                })
              }
            }, (group: IrRuleGroupInfo) => RuleOverridesHelper.fullKey(group.sourceId, group.groupKey))
          }
          .divider({
            strokeWidth: '1px',
            color: $r('sys.color.comp_divider'),
            startMargin: 12,
            endMargin: 12,
          })
          .backgroundColor($r('sys.color.comp_background_list_card'))
          .borderRadius(21)
          .padding(6)
          .clip(true)
        }
      }
      .width('100%')
      .height('100%')
      .padding({
        left: windowLayout.horizontalMargin,
        right: windowLayout.horizontalMargin,
        bottom: 24,
      })
      .clip(false)
      .cachedCount(12, true)
      .edgeEffect(EdgeEffect.Spring)
    }
    .backgroundColor($r('sys.color.background_secondary'))
    .titleMode(HdsNavigationTitleMode.MINI)
    .mode(NavigationMode.Stack)
    .titleBar(buildTitleBarOpts(this.getPageTitle(), this.customMaterialLevel, {
      backIcon: {
        action: (): void => {
          this.getUIContext().getRouter().back();
        }
      },
      bottomBuilder: this.buildSearchBottomBuilder(),
      menu: this.countSupportedGroups() > 0 ? {
        maxCount: 1,
        value: [
          {
            content: {
              label: $r('app.string.rule_groups_enable_all'),
              icon: $r('sys.symbol.checkmark_circle'),
              type: IconStyleMode.NORMAL,
              isEnabled: true,
              componentId: 'enable_all',
              action: () => {
                this.setAllGroups(true);
              }
            }
          },
          {
            content: {
              label: $r('app.string.rule_groups_disable_all'),
              icon: $r('sys.symbol.xmark_circle'),
              type: IconStyleMode.NORMAL,
              isEnabled: true,
              componentId: 'disable_all',
              action: () => {
                this.setAllGroups(false);
              }
            }
          },
          {
            content: {
              label: $r('app.string.rule_groups_reset_default'),
              icon: $r('sys.symbol.arrow_counterclockwise'),
              type: IconStyleMode.NORMAL,
              isEnabled: true,
              componentId: 'reset_default',
              action: () => {
                this.resetDefault();
              }
            }
          },
        ]
      } : {},
    }))
    .hideTitleBar(false)
  }
}
