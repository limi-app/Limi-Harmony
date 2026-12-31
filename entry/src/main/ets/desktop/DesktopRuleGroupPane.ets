import { IrPreferenceKeys, LimiIrEngine } from '../ir/LimiIrEngine';
import {
  IrRuleGroupInfo,
  IrSourceId,
  RuleOverrides,
  RuleOverridesHelper,
} from '../ir/LimiIrModel';
import { PreferencesHelper } from '../utils/PreferencesHelper';
import { SwitchItem } from '../components/PreferenceGroup';

class DesktopRuleGroupDataSource implements IDataSource {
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

export class DesktopRuleGroupController {
  onEnableAll: () => void = () => {
  };
  onDisableAll: () => void = () => {
  };
  onResetDefault: () => void = () => {
  };
}

@ComponentV2
export struct DesktopRuleGroupPane {
  @Param sourceId: string = IrSourceId.CLEAR_URLS;
  @Param controller: DesktopRuleGroupController = new DesktopRuleGroupController();
  @Event onOverridesChanged: () => void = () => {
  };
  @Local allGroups: IrRuleGroupInfo[] = [];
  @Local filteredCount: number = 0;
  @Local searchQuery: string = '';
  @Local overrides: RuleOverrides = RuleOverridesHelper.empty();
  private dataSource: DesktopRuleGroupDataSource = new DesktopRuleGroupDataSource();
  private listScroller: Scroller = new Scroller();

  aboutToAppear(): void {
    this.controller.onEnableAll = () => {
      this.setAllGroups(true);
    };
    this.controller.onDisableAll = () => {
      this.setAllGroups(false);
    };
    this.controller.onResetDefault = () => {
      this.resetDefault();
    };
    this.loadGroups();
  }

  @Monitor('sourceId')
  onSourceIdChanged(): void {
    this.searchQuery = '';
    this.loadGroups();
  }

  private loadGroups(): void {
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

  private applyFilter(): void {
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

  private getSourceTitleText(): string {
    try {
      const hostContext = this.getUIContext().getHostContext();
      if (hostContext !== undefined) {
        const res = this.sourceId === IrSourceId.UNTRACKER
          ? $r('app.string.untracker_rule')
          : $r('app.string.clear_urls_rule');
        return hostContext.resourceManager.getStringSync(res.id);
      }
    } catch (_e) {
    }
    return this.sourceId === IrSourceId.UNTRACKER ? 'Untracker App' : 'ClearURLs.xyz';
  }

  private isGroupEnabled(group: IrRuleGroupInfo): boolean {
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

  private countEnabledSupportedGroups(): number {
    let count = 0;
    for (let i = 0; i < this.allGroups.length; i++) {
      if (this.isGroupEnabled(this.allGroups[i])) {
        count += 1;
      }
    }
    return count;
  }

  private countSupportedGroups(): number {
    let count = 0;
    for (let i = 0; i < this.allGroups.length; i++) {
      if (this.allGroups[i].supported) {
        count += 1;
      }
    }
    return count;
  }

  private toggleGroup(group: IrRuleGroupInfo, enabled: boolean): void {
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
    this.onOverridesChanged();
  }

  private setAllGroups(enabled: boolean): void {
    const next = RuleOverridesHelper.setAllGroupsForSource(this.overrides, this.allGroups, enabled);
    this.overrides = next;
    LimiIrEngine.saveRuleOverrides(next);
    this.onOverridesChanged();
  }

  private resetDefault(): void {
    const next = RuleOverridesHelper.resetSource(this.overrides, this.sourceId);
    this.overrides = next;
    LimiIrEngine.saveRuleOverrides(next);
    this.onOverridesChanged();
  }

  private buildGroupSummary(group: IrRuleGroupInfo): string | Resource {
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
    Column({ space: 12 }) {
      if (this.allGroups.length > 0) {
        Search({
          value: this.searchQuery,
          placeholder: $r('app.string.rule_groups_search_in_source', this.getSourceTitleText()),
        })
          .id('desktop_rule_group_search')
          .width('100%')
          .height(40)
          .backgroundColor($r('sys.color.comp_background_list_card'))
          .onChange((value: string) => {
            this.searchQuery = value;
            this.applyFilter();
          })
      }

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
            .padding({ top: 64, bottom: 64 })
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
              .margin({ left: 14, top: 4 })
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
      .layoutWeight(1)
      .cachedCount(12, true)
      .scrollBar(BarState.Auto)
      .edgeEffect(EdgeEffect.Spring)
    }
    .width('100%')
    .height('100%')
    .padding({ left: 24, right: 24, top: 4, bottom: 24 })
  }
}
