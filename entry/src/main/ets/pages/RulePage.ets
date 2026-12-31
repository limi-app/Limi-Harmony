import { RuleIds } from '../logic/Rule';
import { PreferencesHelper } from '../utils/PreferencesHelper';
import { ListGroupSection, PreferenceGroup, PreferenceItem, SwitchItem } from '../components/PreferenceGroup';
import { RuleGroupParams } from '../data/model/RouteParams';
import { IrPreferenceKeys, LimiIrEngine } from '../ir/LimiIrEngine';
import { IrRuleGroupInfo, IrSourceId, RuleOverrides, RuleOverridesHelper } from '../ir/LimiIrModel';
import { formatTimestamp } from '../utils/DateUtils';
import { spacingText } from 'pangu_cjk';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';

/**
 * 规则标识常量，值派生自 RuleIds，确保唯一真实来源。
 * 使用 class 静态常量替代 enum：ArkTS 不支持字符串枚举的计算成员。
 */
export class RuleId {
  static readonly UTM_PARAMS: string = RuleIds.UTM_PARAMS;
  static readonly UTM_ENHANCED: string = RuleIds.UTM_PARAMS_ENHANCED;
  static readonly FIREFOX_QUERY_STRIPPING: string = RuleIds.FIREFOX_QUERY_STRIPPING;
  static readonly BRAVE_CLEAN_URLS: string = RuleIds.BRAVE_CLEAN_URLS;
  static readonly BRAVE_DEBOUNCE: string = RuleIds.BRAVE_DEBOUNCE;
  static readonly BRAVE_QUERY_FILTER: string = RuleIds.BRAVE_QUERY_FILTER;
  static readonly CLEAR_URLS: string = RuleIds.CLEAR_URLS;
  static readonly UNTRACKER: string = RuleIds.UNTRACKER;
}

export interface RuleItem extends PreferenceItem {
  id: string;
  title: string | Resource;
  summary: string | Resource;
}

interface GroupStats {
  hasGroups: boolean;
  enabledCount: number;
  supportedCount: number;
}

@ComponentV2
export struct RulePage {
  @Local ruleStates: Map<string, boolean> = new Map<string, boolean>([
    [RuleId.UTM_PARAMS, true],
    [RuleId.UTM_ENHANCED, false],
    [RuleId.FIREFOX_QUERY_STRIPPING, false],
    [RuleId.BRAVE_CLEAN_URLS, false],
    [RuleId.BRAVE_DEBOUNCE, false],
    [RuleId.BRAVE_QUERY_FILTER, false],
    [RuleId.CLEAR_URLS, false],
    [RuleId.UNTRACKER, false],
  ]);
  @Local clearUrlsHasGroups: boolean = false;
  @Local clearUrlsEnabledGroups: number = 0;
  @Local clearUrlsSupportedGroups: number = 0;
  @Local untrackerHasGroups: boolean = false;
  @Local untrackerEnabledGroups: number = 0;
  @Local untrackerSupportedGroups: number = 0;
  @Param cloudVersionTime: number = 0;
  @Param braveCleanUrlsVersion: string = '';
  @Param braveDebounceVersion: string = '';
  @Param braveQueryFilterVersion: string = '';
  @Param clearUrlsVersion: string = '';
  @Param untrackerVersion: string = '';
  @Param overridesRevision: number = 0;
  @Event onCloudRuleEnabledChange: (id: string, value: boolean) => void = () => {
  };
  @Event onOpenRuleGroups: ((sourceId: string) => void) | undefined = undefined;
  private readonly localRuleItems: RuleItem[] = [
    {
      id: RuleId.UTM_PARAMS,
      title: $r('app.string.utm_rule'),
      summary: $r('app.string.utm_rule_desc'),
    },
    {
      id: RuleId.UTM_ENHANCED,
      title: $r('app.string.utm_enhanced_rule'),
      summary: $r('app.string.utm_enhanced_rule_desc'),
    },
  ];
  private readonly cloudRuleItems: RuleItem[] = [
    {
      id: RuleId.FIREFOX_QUERY_STRIPPING,
      title: $r('app.string.firefox_query_stripping_rule'),
      summary: $r('app.string.cloud_rules_not_synced'),
    },
    {
      id: RuleId.BRAVE_CLEAN_URLS,
      title: $r('app.string.brave_clean_urls_rule'),
      summary: $r('app.string.cloud_rules_not_synced'),
    },
    {
      id: RuleId.BRAVE_QUERY_FILTER,
      title: $r('app.string.brave_query_filter_rule'),
      summary: $r('app.string.cloud_rules_not_synced'),
    },
    {
      id: RuleId.BRAVE_DEBOUNCE,
      title: $r('app.string.brave_debounce_rule'),
      summary: $r('app.string.cloud_rules_not_synced'),
    },
    {
      id: RuleId.CLEAR_URLS,
      title: $r('app.string.clear_urls_rule'),
      summary: $r('app.string.cloud_rules_not_synced'),
    },
    {
      id: RuleId.UNTRACKER,
      title: $r('app.string.untracker_rule'),
      summary: $r('app.string.cloud_rules_not_synced'),
    },
  ];
  private readonly ruleSections: ListGroupSection[] = [
    new ListGroupSection(
      $r('app.string.local_rules_group'),
      this.localRuleItems,
      (item: PreferenceItem) => (item as RuleItem).id,
    ),
    new ListGroupSection(
      $r('app.string.cloud_rules_group'),
      this.cloudRuleItems,
      (item: PreferenceItem) => (item as RuleItem).id,
    ),
  ];

  async aboutToAppear(): Promise<void> {
    this.ruleStates = new Map<string, boolean>([
      [RuleId.UTM_PARAMS, PreferencesHelper.getBoolean(RuleIds.UTM_PARAMS, true)],
      [RuleId.UTM_ENHANCED, PreferencesHelper.getBoolean(RuleIds.UTM_PARAMS_ENHANCED, false)],
      [RuleId.FIREFOX_QUERY_STRIPPING, PreferencesHelper.getBoolean(RuleIds.FIREFOX_QUERY_STRIPPING, false)],
      [RuleId.BRAVE_CLEAN_URLS, PreferencesHelper.getBoolean(RuleIds.BRAVE_CLEAN_URLS, false)],
      [RuleId.BRAVE_DEBOUNCE, PreferencesHelper.getBoolean(RuleIds.BRAVE_DEBOUNCE, false)],
      [RuleId.BRAVE_QUERY_FILTER, PreferencesHelper.getBoolean(RuleIds.BRAVE_QUERY_FILTER, false)],
      [RuleId.CLEAR_URLS, PreferencesHelper.getBoolean(RuleIds.CLEAR_URLS, false)],
      [RuleId.UNTRACKER, PreferencesHelper.getBoolean(RuleIds.UNTRACKER, false)],
    ]);
    this.refreshGroupStats();
  }

  @Monitor('clearUrlsVersion', 'untrackerVersion', 'overridesRevision')
  onGroupInputsChanged(): void {
    this.refreshGroupStats();
  }

  private computeGroupStats(groups: IrRuleGroupInfo[], overrides: RuleOverrides): GroupStats {
    let supportedCount = 0;
    let enabledCount = 0;
    for (let i = 0; i < groups.length; i++) {
      const group = groups[i];
      if (!group.supported) {
        continue;
      }
      supportedCount += 1;
      if (RuleOverridesHelper.isGroupEnabled(overrides, group.sourceId, group.groupKey, group.defaultEnabled)) {
        enabledCount += 1;
      }
    }
    const stats: GroupStats = {
      hasGroups: groups.length > 0,
      enabledCount: enabledCount,
      supportedCount: supportedCount,
    };
    return stats;
  }

  refreshGroupStats(): void {
    const overrides = LimiIrEngine.loadRuleOverrides();
    const clearUrlsRaw = PreferencesHelper.getString(IrPreferenceKeys.CLEAR_URLS_RULES, '');
    const cuGroups = LimiIrEngine.clearUrlsGroups(clearUrlsRaw);
    const cuStats = this.computeGroupStats(cuGroups, overrides);
    this.clearUrlsHasGroups = cuStats.hasGroups;
    this.clearUrlsEnabledGroups = cuStats.enabledCount;
    this.clearUrlsSupportedGroups = cuStats.supportedCount;

    const untrackerRaw = PreferencesHelper.getString(IrPreferenceKeys.UNTRACKER_RULES, '');
    const utGroups = LimiIrEngine.untrackerGroups(untrackerRaw);
    const utStats = this.computeGroupStats(utGroups, overrides);
    this.untrackerHasGroups = utStats.hasGroups;
    this.untrackerEnabledGroups = utStats.enabledCount;
    this.untrackerSupportedGroups = utStats.supportedCount;
  }

  isRuleEnabled(id: string): boolean {
    const value = this.ruleStates.get(id);
    return value ?? false;
  }

  canOpenRuleGroups(id: string): boolean {
    if (id === RuleId.CLEAR_URLS) {
      return this.clearUrlsHasGroups;
    }
    if (id === RuleId.UNTRACKER) {
      return this.untrackerHasGroups;
    }
    return false;
  }

  setRuleEnabled(id: string, value: boolean): void {
    const next = new Map<string, boolean>(this.ruleStates);
    next.set(id, value);
    this.ruleStates = next;
    PreferencesHelper.setBoolean(id, value);
    if (id === RuleId.FIREFOX_QUERY_STRIPPING ||
      id === RuleId.BRAVE_CLEAN_URLS ||
      id === RuleId.BRAVE_DEBOUNCE ||
      id === RuleId.BRAVE_QUERY_FILTER ||
      id === RuleId.CLEAR_URLS ||
      id === RuleId.UNTRACKER) {
      this.onCloudRuleEnabledChange(id, value);
    }
  }

  openRuleGroups(id: string): void {
    const sourceId = id === RuleId.CLEAR_URLS ? IrSourceId.CLEAR_URLS : IrSourceId.UNTRACKER;
    if (this.onOpenRuleGroups !== undefined) {
      this.onOpenRuleGroups(sourceId);
      return;
    }
    const params: RuleGroupParams = {
      sourceId: sourceId,
    };
    try {
      this.getUIContext().getRouter().pushUrl({
        url: 'pages/RuleGroupPage',
        params: params,
      }).catch((err: BusinessError) => {
        hilog.error(0x0001, 'RulePage', `pushUrl RuleGroupPage failed: ${err.code} ${err.message}`);
      });
    } catch (e) {
      hilog.error(0x0001, 'RulePage', `pushUrl RuleGroupPage failed: ${e}`);
    }
  }

  private formatVersionWithGroups(
    versionHash: string,
    enabledCount: number,
    supportedCount: number,
  ): string | Resource {
    if (versionHash.length === 0) {
      return $r('app.string.cloud_rules_not_synced');
    }
    const shortHash = versionHash.substring(0, 8);
    if (supportedCount <= 0) {
      return $r('app.string.cloud_rules_version', shortHash);
    }
    try {
      const hostContext = this.getUIContext().getHostContext();
      if (hostContext !== undefined) {
        const resMgr = hostContext.resourceManager;
        const base = resMgr.getStringSync($r('app.string.cloud_rules_version').id, shortHash);
        const groupPart = resMgr.getStringSync(
          $r('app.string.rule_groups_enabled_summary').id,
          enabledCount,
          supportedCount,
        );
        return `${base} · ${groupPart}`;
      }
    } catch (_e) {
    }
    return $r('app.string.cloud_rules_version', shortHash);
  }

  getRuleItemSummary(item: RuleItem): string | Resource {
    if (item.id === RuleId.FIREFOX_QUERY_STRIPPING) {
      if (this.cloudVersionTime > 0) {
        return $r('app.string.cloud_rules_version', spacingText(formatTimestamp(this.cloudVersionTime)));
      }
      return $r('app.string.cloud_rules_not_synced');
    }
    if (item.id === RuleId.BRAVE_CLEAN_URLS) {
      return this.braveCleanUrlsVersion.length > 0
        ? $r('app.string.cloud_rules_version', this.braveCleanUrlsVersion.substring(0, 8))
        : $r('app.string.cloud_rules_not_synced');
    }
    if (item.id === RuleId.BRAVE_DEBOUNCE) {
      return this.braveDebounceVersion.length > 0
        ? $r('app.string.cloud_rules_version', this.braveDebounceVersion.substring(0, 8))
        : $r('app.string.cloud_rules_not_synced');
    }
    if (item.id === RuleId.BRAVE_QUERY_FILTER) {
      return this.braveQueryFilterVersion.length > 0
        ? $r('app.string.cloud_rules_version', this.braveQueryFilterVersion.substring(0, 8))
        : $r('app.string.cloud_rules_not_synced');
    }
    if (item.id === RuleId.CLEAR_URLS) {
      return this.formatVersionWithGroups(
        this.clearUrlsVersion,
        this.clearUrlsEnabledGroups,
        this.clearUrlsSupportedGroups,
      );
    }
    if (item.id === RuleId.UNTRACKER) {
      return this.formatVersionWithGroups(
        this.untrackerVersion,
        this.untrackerEnabledGroups,
        this.untrackerSupportedGroups,
      );
    }
    return item.summary;
  }

  @Builder
  renderRuleItem(item: PreferenceItem, index: number) {
    SwitchItem({
      title: (item as RuleItem).title,
      summary: this.getRuleItemSummary(item as RuleItem),
      checked: this.isRuleEnabled((item as RuleItem).id),
      clickable: this.canOpenRuleGroups((item as RuleItem).id),
      onChange: (value: boolean) => {
        this.setRuleEnabled((item as RuleItem).id, value);
      },
      onItemClick: () => {
        this.openRuleGroups((item as RuleItem).id);
      },
    })
  }

  build() {
    PreferenceGroup({
      sections: this.ruleSections,
      itemContent: (item: PreferenceItem, index: number) => {
        this.renderRuleItem(item, index);
      },
    })
  }
}
