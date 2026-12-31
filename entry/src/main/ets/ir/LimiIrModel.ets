/**
 * Cross-platform Limi IR wire types and pure-ArkTS RuleOverrides utilities.
 * Matches `limi-ir-core` serde JSON schema identically across Android and HarmonyOS.
 */

export const LIMI_IR_VERSION: number = 1;

export class IrSourceId {
  static readonly UTM: string = 'utm';
  static readonly UTM_ENHANCED: string = 'utm_enhanced';
  static readonly FIREFOX: string = 'firefox';
  static readonly BRAVE_CLEAN_URLS: string = 'brave_clean_urls';
  static readonly BRAVE_DEBOUNCE: string = 'brave_debounce';
  static readonly BRAVE_QUERY_FILTER: string = 'brave_query_filter';
  static readonly CLEAR_URLS: string = 'clear_urls';
  static readonly UNTRACKER: string = 'untracker';
}

export class IrSourceMask {
  static readonly UTM: number = 1 << 0;
  static readonly UTM_ENHANCED: number = 1 << 1;
  static readonly FIREFOX: number = 1 << 2;
  static readonly BRAVE_CLEAN_URLS: number = 1 << 3;
  static readonly BRAVE_DEBOUNCE: number = 1 << 4;
  static readonly BRAVE_QUERY_FILTER: number = 1 << 5;
  static readonly CLEAR_URLS: number = 1 << 6;
  static readonly UNTRACKER: number = 1 << 7;
}

export class IrConflictPolicyCode {
  static readonly PER_SOURCE_EXACT: number = 0;
  static readonly EXEMPTION_WINS: number = 1;
}

export interface IrSourceInputs {
  revision: number;
  firefoxJson: string;
  firefoxStripList: string[];
  firefoxAllowList: string[];
  firefoxLastModified: number;
  braveCleanUrlsRaw: string;
  braveDebounceRaw: string;
  braveQueryFilterRaw: string;
  clearUrlsRaw: string;
  untrackerRaw: string;
}

export interface IrRuleGroupInfo {
  sourceId: string;
  groupKey: string;
  name: string;
  description: string;
  defaultEnabled: boolean;
  ruleCount: number;
  supported: boolean;
}

export interface RuleOverrides {
  disabledGroups: string[];
  enabledDefaultOffGroups: string[];
}

export interface IrAppliedRuleTrace {
  stage: string;
  ruleId: string;
  sourceMask: number;
  detail: string;
}

export interface IrCleanResult {
  cleanedUrl: string;
  changed: boolean;
  traces: IrAppliedRuleTrace[];
  callbackErrors: string[];
}

export interface IrCompileDiagnostic {
  sourceId: string;
  groupKey?: string;
  message: string;
}

export interface IrCompiledModuleSummary {
  irVersion: number;
  groups: IrRuleGroupInfo[];
  rules: Object[];
  diagnostics: IrCompileDiagnostic[];
}

export function createEmptySourceInputs(): IrSourceInputs {
  const inputs: IrSourceInputs = {
    revision: 0,
    firefoxJson: '',
    firefoxStripList: [],
    firefoxAllowList: [],
    firefoxLastModified: 0,
    braveCleanUrlsRaw: '',
    braveDebounceRaw: '',
    braveQueryFilterRaw: '',
    clearUrlsRaw: '',
    untrackerRaw: '',
  };
  return inputs;
}

export function cloneInputsWithRevision(inputs: IrSourceInputs, revision: number): IrSourceInputs {
  const copy: IrSourceInputs = {
    revision: revision,
    firefoxJson: inputs.firefoxJson,
    firefoxStripList: inputs.firefoxStripList.slice(),
    firefoxAllowList: inputs.firefoxAllowList.slice(),
    firefoxLastModified: inputs.firefoxLastModified,
    braveCleanUrlsRaw: inputs.braveCleanUrlsRaw,
    braveDebounceRaw: inputs.braveDebounceRaw,
    braveQueryFilterRaw: inputs.braveQueryFilterRaw,
    clearUrlsRaw: inputs.clearUrlsRaw,
    untrackerRaw: inputs.untrackerRaw,
  };
  return copy;
}

function dedupeStrings(items: string[]): string[] {
  const seen: Record<string, boolean> = {};
  const result: string[] = [];
  for (let i = 0; i < items.length; i++) {
    const val = items[i];
    if (typeof val === 'string' && val.length > 0 && !seen[val]) {
      seen[val] = true;
      result.push(val);
    }
  }
  return result;
}

function removeKey(items: string[], target: string): string[] {
  const result: string[] = [];
  for (let i = 0; i < items.length; i++) {
    if (items[i] !== target) {
      result.push(items[i]);
    }
  }
  return result;
}

function addKey(items: string[], target: string): string[] {
  for (let i = 0; i < items.length; i++) {
    if (items[i] === target) {
      return items.slice();
    }
  }
  const next = items.slice();
  next.push(target);
  return next;
}

export class RuleOverridesHelper {
  static empty(): RuleOverrides {
    const overrides: RuleOverrides = {
      disabledGroups: [],
      enabledDefaultOffGroups: [],
    };
    return overrides;
  }

  static fullKey(sourceId: string, groupKey: string): string {
    return `${sourceId}:${groupKey}`;
  }

  static decode(raw: string): RuleOverrides {
    if (raw.trim().length === 0) {
      return RuleOverridesHelper.empty();
    }
    try {
      const parsed = JSON.parse(raw) as Record<string, Object>;
      const rawDisabled = parsed['disabledGroups'];
      const rawEnabledOff = parsed['enabledDefaultOffGroups'];
      const disabledGroups: string[] = Array.isArray(rawDisabled)
        ? dedupeStrings(rawDisabled as string[])
        : [];
      const enabledDefaultOffGroups: string[] = Array.isArray(rawEnabledOff)
        ? dedupeStrings(rawEnabledOff as string[])
        : [];
      const out: RuleOverrides = {
        disabledGroups: disabledGroups,
        enabledDefaultOffGroups: enabledDefaultOffGroups,
      };
      return out;
    } catch (_e) {
      return RuleOverridesHelper.empty();
    }
  }

  static encode(overrides: RuleOverrides): string {
    return JSON.stringify(overrides);
  }

  static isGroupEnabled(
    overrides: RuleOverrides,
    sourceId: string,
    groupKey: string,
    defaultEnabled: boolean,
  ): boolean {
    const key = RuleOverridesHelper.fullKey(sourceId, groupKey);
    if (defaultEnabled) {
      return overrides.disabledGroups.indexOf(key) < 0;
    }
    return overrides.enabledDefaultOffGroups.indexOf(key) >= 0;
  }

  static withGroupEnabled(
    overrides: RuleOverrides,
    sourceId: string,
    groupKey: string,
    defaultEnabled: boolean,
    enabled: boolean,
  ): RuleOverrides {
    const key = RuleOverridesHelper.fullKey(sourceId, groupKey);
    if (defaultEnabled) {
      const nextDisabled = enabled
        ? removeKey(overrides.disabledGroups, key)
        : addKey(overrides.disabledGroups, key);
      const nextEnabledOff = removeKey(overrides.enabledDefaultOffGroups, key);
      const out: RuleOverrides = {
        disabledGroups: nextDisabled,
        enabledDefaultOffGroups: nextEnabledOff,
      };
      return out;
    }
    const nextEnabledOff = enabled
      ? addKey(overrides.enabledDefaultOffGroups, key)
      : removeKey(overrides.enabledDefaultOffGroups, key);
    const nextDisabled = removeKey(overrides.disabledGroups, key);
    const out: RuleOverrides = {
      disabledGroups: nextDisabled,
      enabledDefaultOffGroups: nextEnabledOff,
    };
    return out;
  }

  static resetSource(overrides: RuleOverrides, sourceId: string): RuleOverrides {
    const prefix = `${sourceId}:`;
    const nextDisabled: string[] = [];
    for (let i = 0; i < overrides.disabledGroups.length; i++) {
      if (!overrides.disabledGroups[i].startsWith(prefix)) {
        nextDisabled.push(overrides.disabledGroups[i]);
      }
    }
    const nextEnabledOff: string[] = [];
    for (let i = 0; i < overrides.enabledDefaultOffGroups.length; i++) {
      if (!overrides.enabledDefaultOffGroups[i].startsWith(prefix)) {
        nextEnabledOff.push(overrides.enabledDefaultOffGroups[i]);
      }
    }
    const out: RuleOverrides = {
      disabledGroups: nextDisabled,
      enabledDefaultOffGroups: nextEnabledOff,
    };
    return out;
  }

  static setAllGroupsForSource(
    overrides: RuleOverrides,
    groups: IrRuleGroupInfo[],
    enabled: boolean,
  ): RuleOverrides {
    let updated = overrides;
    for (let i = 0; i < groups.length; i++) {
      const group = groups[i];
      if (!group.supported) {
        continue;
      }
      updated = RuleOverridesHelper.withGroupEnabled(
        updated,
        group.sourceId,
        group.groupKey,
        group.defaultEnabled,
        enabled,
      );
    }
    return updated;
  }
}
