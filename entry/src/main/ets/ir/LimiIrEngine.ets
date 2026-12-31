import limiIrNative from 'liblimi_ir_ohos.so';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { RuleConfig } from '../data/rules/RuleConfig';
import { PreferencesHelper } from '../utils/PreferencesHelper';
import {
  cloneInputsWithRevision,
  IrAppliedRuleTrace,
  IrCleanResult,
  IrCompileDiagnostic,
  IrCompiledModuleSummary,
  IrConflictPolicyCode,
  IrRuleGroupInfo,
  IrSourceId,
  IrSourceInputs,
  IrSourceMask,
  RuleOverrides,
  RuleOverridesHelper,
} from './LimiIrModel';

const TAG: string = 'LimiIrEngine';
const DOMAIN: number = 0x0000;

export class IrPreferenceKeys {
  static readonly FIREFOX_STRIP_LIST: string = 'firefox_query_stripping_strip_list';
  static readonly FIREFOX_ALLOW_LIST: string = 'firefox_query_stripping_allow_list';
  static readonly FIREFOX_LAST_MODIFIED: string = 'firefox_query_stripping_last_modified';
  static readonly BRAVE_CLEAN_URLS_RULES: string = 'brave_clean_urls_rules_json';
  static readonly BRAVE_DEBOUNCE_RULES: string = 'brave_debounce_rules_json';
  static readonly BRAVE_QUERY_FILTER_RULES: string = 'brave_query_filter_rules_json';
  static readonly CLEAR_URLS_RULES: string = 'clear_urls_rules_json';
  static readonly UNTRACKER_RULES: string = 'untracker_rules_raw';
  static readonly RULE_OVERRIDES: string = 'rule_overrides';
}

export type RedirectFetchFn = (url: string) => Promise<string | null>;
export type BodyFetchFn = (url: string) => Promise<string | null>;

class GroupCacheEntry {
  raw: string = '';
  groups: IrRuleGroupInfo[] = [];
}

/**
 * On-device HarmonyOS Limi IR façade backed directly by the cross-platform Rust
 * `liblimi_ir_ohos.so` N-API bridge.
 */
export class LimiIrEngine {
  private static sharedHandle: number = 0;
  private static revisionSeq: number = 0;
  private static lastSyncedSignature: string = '';
  private static clearUrlsGroupCache: GroupCacheEntry = new GroupCacheEntry();
  private static untrackerGroupCache: GroupCacheEntry = new GroupCacheEntry();

  private static ensureHandle(): number {
    if (LimiIrEngine.sharedHandle <= 0) {
      const handle = limiIrNative.nativeCreateEngine();
      if (handle <= 0) {
        throw new Error('Failed to create native LimiIrEngine handle');
      }
      LimiIrEngine.sharedHandle = handle;
      LimiIrEngine.lastSyncedSignature = '';
    }
    return LimiIrEngine.sharedHandle;
  }

  static nativeVersion(): number {
    return limiIrNative.nativeVersion();
  }

  static compileSource(sourceId: string, rawPayload: string): IrCompiledModuleSummary {
    const rawJson = limiIrNative.nativeCompileSource(sourceId, rawPayload);
    return LimiIrEngine.parseCompiledModule(rawJson);
  }

  static syncInputs(inputs: IrSourceInputs): number {
    const handle = LimiIrEngine.ensureHandle();
    const normalized = cloneInputsWithRevision(inputs, 0);
    const signature = JSON.stringify(normalized);
    if (signature === LimiIrEngine.lastSyncedSignature) {
      return handle;
    }
    LimiIrEngine.revisionSeq += 1;
    const payload = JSON.stringify(cloneInputsWithRevision(normalized, LimiIrEngine.revisionSeq));
    const ok = limiIrNative.nativeUpdateSources(handle, payload);
    if (ok) {
      LimiIrEngine.lastSyncedSignature = signature;
    }
    return handle;
  }

  static cleanUrlSync(
    url: string,
    inputs: IrSourceInputs,
    activeMask: number,
    overrides: RuleOverrides,
    conflictPolicy: number = IrConflictPolicyCode.PER_SOURCE_EXACT,
    collectTrace: boolean = false,
  ): IrCleanResult {
    const handle = LimiIrEngine.syncInputs(inputs);
    const overridesJson = RuleOverridesHelper.encode(overrides);
    const resultJson = limiIrNative.nativeCleanUrlSync(
      handle,
      url,
      activeMask,
      overridesJson,
      conflictPolicy,
      collectTrace,
    );
    return LimiIrEngine.parseCleanResult(resultJson, url);
  }

  static async cleanUrlWithNetwork(
    url: string,
    inputs: IrSourceInputs,
    activeMask: number,
    overrides: RuleOverrides,
    fetchRedirect?: RedirectFetchFn,
    fetchBody?: BodyFetchFn,
    conflictPolicy: number = IrConflictPolicyCode.PER_SOURCE_EXACT,
    collectTrace: boolean = false,
  ): Promise<IrCleanResult> {
    const handle = LimiIrEngine.syncInputs(inputs);
    const overridesJson = RuleOverridesHelper.encode(overrides);
    const resultJson = await limiIrNative.nativeCleanUrlWithNetwork(
      handle,
      url,
      activeMask,
      overridesJson,
      conflictPolicy,
      collectTrace,
      fetchRedirect,
      fetchBody,
    );
    return LimiIrEngine.parseCleanResult(resultJson, url);
  }

  static clearUrlsGroups(clearUrlsRaw: string): IrRuleGroupInfo[] {
    if (clearUrlsRaw.trim().length === 0) {
      return [];
    }
    if (LimiIrEngine.clearUrlsGroupCache.raw === clearUrlsRaw) {
      return LimiIrEngine.clearUrlsGroupCache.groups;
    }
    try {
      const module = LimiIrEngine.compileSource(IrSourceId.CLEAR_URLS, clearUrlsRaw);
      LimiIrEngine.clearUrlsGroupCache.raw = clearUrlsRaw;
      LimiIrEngine.clearUrlsGroupCache.groups = module.groups;
      return module.groups;
    } catch (e) {
      hilog.error(DOMAIN, TAG, `clearUrlsGroups compile failed: ${e}`);
      return [];
    }
  }

  static untrackerGroups(untrackerRaw: string): IrRuleGroupInfo[] {
    if (untrackerRaw.trim().length === 0) {
      return [];
    }
    if (LimiIrEngine.untrackerGroupCache.raw === untrackerRaw) {
      return LimiIrEngine.untrackerGroupCache.groups;
    }
    try {
      const module = LimiIrEngine.compileSource(IrSourceId.UNTRACKER, untrackerRaw);
      LimiIrEngine.untrackerGroupCache.raw = untrackerRaw;
      LimiIrEngine.untrackerGroupCache.groups = module.groups;
      return module.groups;
    } catch (e) {
      hilog.error(DOMAIN, TAG, `untrackerGroups compile failed: ${e}`);
      return [];
    }
  }

  static loadCurrentInputs(): IrSourceInputs {
    const lastModified = PreferencesHelper.getLong(IrPreferenceKeys.FIREFOX_LAST_MODIFIED, 0);
    const inputs: IrSourceInputs = {
      revision: 0,
      firefoxJson: '',
      firefoxStripList: PreferencesHelper.getStringArray(IrPreferenceKeys.FIREFOX_STRIP_LIST, []),
      firefoxAllowList: PreferencesHelper.getStringArray(IrPreferenceKeys.FIREFOX_ALLOW_LIST, []),
      firefoxLastModified: lastModified > 0 ? lastModified : 0,
      braveCleanUrlsRaw: PreferencesHelper.getString(IrPreferenceKeys.BRAVE_CLEAN_URLS_RULES, ''),
      braveDebounceRaw: PreferencesHelper.getString(IrPreferenceKeys.BRAVE_DEBOUNCE_RULES, ''),
      braveQueryFilterRaw: PreferencesHelper.getString(IrPreferenceKeys.BRAVE_QUERY_FILTER_RULES, ''),
      clearUrlsRaw: PreferencesHelper.getString(IrPreferenceKeys.CLEAR_URLS_RULES, ''),
      untrackerRaw: PreferencesHelper.getString(IrPreferenceKeys.UNTRACKER_RULES, ''),
    };
    return inputs;
  }

  static loadRuleOverrides(): RuleOverrides {
    const raw = PreferencesHelper.getString(IrPreferenceKeys.RULE_OVERRIDES, '');
    return RuleOverridesHelper.decode(raw);
  }

  static saveRuleOverrides(overrides: RuleOverrides): void {
    PreferencesHelper.setString(IrPreferenceKeys.RULE_OVERRIDES, RuleOverridesHelper.encode(overrides));
  }

  static activeMaskFromConfig(config: RuleConfig): number {
    let mask = 0;
    if (config.UTMParams) {
      mask = mask | IrSourceMask.UTM;
    }
    if (config.UTMParamsEnhanced) {
      mask = mask | IrSourceMask.UTM_ENHANCED;
    }
    if (config.firefoxQueryStripping) {
      mask = mask | IrSourceMask.FIREFOX;
    }
    if (config.braveCleanUrls) {
      mask = mask | IrSourceMask.BRAVE_CLEAN_URLS;
    }
    if (config.braveDebounce) {
      mask = mask | IrSourceMask.BRAVE_DEBOUNCE;
    }
    if (config.braveQueryFilter) {
      mask = mask | IrSourceMask.BRAVE_QUERY_FILTER;
    }
    if (config.clearUrls) {
      mask = mask | IrSourceMask.CLEAR_URLS;
    }
    if (config.untracker) {
      mask = mask | IrSourceMask.UNTRACKER;
    }
    return mask;
  }

  private static parseCleanResult(json: string, fallbackUrl: string): IrCleanResult {
    try {
      const parsed = JSON.parse(json) as Record<string, Object>;
      const cleanedUrl = typeof parsed['cleanedUrl'] === 'string'
        ? (parsed['cleanedUrl'] as string)
        : fallbackUrl;
      const changed = parsed['changed'] === true;
      const traces = Array.isArray(parsed['traces'])
        ? (parsed['traces'] as IrAppliedRuleTrace[])
        : [];
      const callbackErrors = Array.isArray(parsed['callbackErrors'])
        ? (parsed['callbackErrors'] as string[])
        : [];
      const out: IrCleanResult = {
        cleanedUrl: cleanedUrl,
        changed: changed,
        traces: traces,
        callbackErrors: callbackErrors,
      };
      return out;
    } catch (e) {
      hilog.error(DOMAIN, TAG, `parseCleanResult failed: ${e}`);
      const fallback: IrCleanResult = {
        cleanedUrl: fallbackUrl,
        changed: false,
        traces: [],
        callbackErrors: [],
      };
      return fallback;
    }
  }

  private static parseCompiledModule(json: string): IrCompiledModuleSummary {
    const parsed = JSON.parse(json) as Record<string, Object>;
    const rawGroups = Array.isArray(parsed['groups']) ? (parsed['groups'] as Record<string, Object>[]) : [];
    const groups: IrRuleGroupInfo[] = [];
    for (let i = 0; i < rawGroups.length; i++) {
      const g = rawGroups[i];
      const info: IrRuleGroupInfo = {
        sourceId: typeof g['sourceId'] === 'string' ? (g['sourceId'] as string) : '',
        groupKey: typeof g['groupKey'] === 'string' ? (g['groupKey'] as string) : '',
        name: typeof g['name'] === 'string' ? (g['name'] as string) : '',
        description: typeof g['description'] === 'string' ? (g['description'] as string) : '',
        defaultEnabled: g['defaultEnabled'] !== false,
        ruleCount: typeof g['ruleCount'] === 'number' ? (g['ruleCount'] as number) : 0,
        supported: g['supported'] !== false,
      };
      groups.push(info);
    }
    const rules = Array.isArray(parsed['rules']) ? (parsed['rules'] as Object[]) : [];
    const diagnostics = Array.isArray(parsed['diagnostics'])
      ? (parsed['diagnostics'] as IrCompileDiagnostic[])
      : [];
    const irVersion = typeof parsed['irVersion'] === 'number' ? (parsed['irVersion'] as number) : 1;
    const summary: IrCompiledModuleSummary = {
      irVersion: irVersion,
      groups: groups,
      rules: rules,
      diagnostics: diagnostics,
    };
    return summary;
  }
}
