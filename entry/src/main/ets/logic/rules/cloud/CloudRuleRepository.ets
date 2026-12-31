import { fetchText } from '../../../utils/HttpUtil';
import { PreferencesHelper } from '../../../utils/PreferencesHelper';
import { IrPreferenceKeys, LimiIrEngine } from '../../../ir/LimiIrEngine';
import { IrSourceId } from '../../../ir/LimiIrModel';
import { contentHash } from './ContentHash';

export class FirefoxRuleKeys {
  static readonly QUERY_STRIPPING_STRIP_LIST: string = IrPreferenceKeys.FIREFOX_STRIP_LIST;
  static readonly QUERY_STRIPPING_ALLOW_LIST: string = IrPreferenceKeys.FIREFOX_ALLOW_LIST;
  static readonly QUERY_STRIPPING_LAST_MODIFIED: string = IrPreferenceKeys.FIREFOX_LAST_MODIFIED;
}

export class CleanUrlsRuleKeys {
  static readonly RULES: string = IrPreferenceKeys.BRAVE_CLEAN_URLS_RULES;
  static readonly VERSION_HASH: string = 'brave_clean_urls_version_hash';
}

export class DebounceRuleKeys {
  static readonly RULES: string = IrPreferenceKeys.BRAVE_DEBOUNCE_RULES;
  static readonly VERSION_HASH: string = 'brave_debounce_version_hash';
}

export class QueryFilterRuleKeys {
  static readonly RULES: string = IrPreferenceKeys.BRAVE_QUERY_FILTER_RULES;
  static readonly VERSION_HASH: string = 'brave_query_filter_version_hash';
}

export class ClearUrlsRuleKeys {
  static readonly RULES: string = IrPreferenceKeys.CLEAR_URLS_RULES;
  static readonly VERSION_HASH: string = 'clear_urls_version_hash';
}

export class UntrackerRuleKeys {
  static readonly RULES: string = IrPreferenceKeys.UNTRACKER_RULES;
  static readonly VERSION_HASH: string = 'untracker_version_hash';
}

export const GITHUB_TOKEN_KEY: string = 'github_token';

const FIREFOX_QUERY_STRIPPING_URL: string =
  'https://firefox.settings.services.mozilla.com/v1/buckets/main/collections/query-stripping/records';

const BRAVE_CLEAN_URLS_URL: string =
  'https://raw.githubusercontent.com/brave/adblock-lists/master/brave-lists/clean-urls.json';

const BRAVE_DEBOUNCE_URL: string =
  'https://raw.githubusercontent.com/brave/adblock-lists/master/brave-lists/debounce.json';

const BRAVE_QUERY_FILTER_URL: string =
  'https://raw.githubusercontent.com/brave/adblock-lists/master/brave-lists/query-filter.json';

const CLEAR_URLS_DATA_URL: string = 'https://rules1.clearurls.xyz/data.minify.json';
const CLEAR_URLS_HASH_URL: string = 'https://rules1.clearurls.xyz/rules.minify.hash';

const UNTRACKER_RULES_URL: string =
  'https://raw.githubusercontent.com/zhanghai/Untracker/master/app/src/main/java/me/zhanghai/android/untracker/BuiltinRuleList.kt';

interface FirefoxParsedLists {
  stripList: string[];
  allowList: string[];
  lastModified: number;
}

function getStoredGitHubToken(): string {
  return PreferencesHelper.getString(GITHUB_TOKEN_KEY, '');
}

/**
 * 解析 Firefox Remote Settings query-stripping 响应中的 stripList / allowList / last_modified。
 */
export function parseFirefoxQueryStrippingRecords(body: string): FirefoxParsedLists {
  const root = JSON.parse(body) as Record<string, Object>;
  const records = root['data'];
  const stripSet: Record<string, boolean> = {};
  const allowSet: Record<string, boolean> = {};
  const stripList: string[] = [];
  const allowList: string[] = [];
  let maxLastModified: number = 0;

  if (Array.isArray(records)) {
    for (let i = 0; i < records.length; i++) {
      const rec = records[i] as Record<string, Object>;
      const lm = rec['last_modified'];
      if (typeof lm === 'number' && lm > maxLastModified) {
        maxLastModified = lm;
      }
      const rawStrip = rec['stripList'];
      if (Array.isArray(rawStrip)) {
        const stripArr = rawStrip as Object[];
        for (let j = 0; j < stripArr.length; j++) {
          const item = stripArr[j];
          if (typeof item === 'string' && item.length > 0 && !stripSet[item]) {
            stripSet[item] = true;
            stripList.push(item);
          }
        }
      }
      const rawAllow = rec['allowList'];
      if (Array.isArray(rawAllow)) {
        const allowArr = rawAllow as Object[];
        for (let j = 0; j < allowArr.length; j++) {
          const item = allowArr[j];
          if (typeof item === 'string' && item.length > 0 && !allowSet[item]) {
            allowSet[item] = true;
            allowList.push(item);
          }
        }
      }
    }
  }
  const result: FirefoxParsedLists = {
    stripList: stripList,
    allowList: allowList,
    lastModified: maxLastModified,
  };
  return result;
}

// ── Firefox ──────────────────────────────────────────────────────────

export async function syncQueryStripping(): Promise<void> {
  const body = await fetchText(FIREFOX_QUERY_STRIPPING_URL);
  const compiled = LimiIrEngine.compileSource(IrSourceId.FIREFOX, body);
  if (compiled.rules.length === 0) {
    throw new Error('Firefox Query Stripping rules parse failed or empty');
  }
  const parsed = parseFirefoxQueryStrippingRecords(body);
  PreferencesHelper.setStringArray(FirefoxRuleKeys.QUERY_STRIPPING_STRIP_LIST, parsed.stripList);
  PreferencesHelper.setStringArray(FirefoxRuleKeys.QUERY_STRIPPING_ALLOW_LIST, parsed.allowList);
  PreferencesHelper.setLong(FirefoxRuleKeys.QUERY_STRIPPING_LAST_MODIFIED, parsed.lastModified);
}

// ── Brave Clean URLs / Debounce / Query Filter ───────────────────────

export async function syncCleanUrls(): Promise<void> {
  await syncCompiledSource(
    BRAVE_CLEAN_URLS_URL,
    IrSourceId.BRAVE_CLEAN_URLS,
    CleanUrlsRuleKeys.RULES,
    CleanUrlsRuleKeys.VERSION_HASH,
    true,
  );
}

export async function syncDebounce(): Promise<void> {
  await syncCompiledSource(
    BRAVE_DEBOUNCE_URL,
    IrSourceId.BRAVE_DEBOUNCE,
    DebounceRuleKeys.RULES,
    DebounceRuleKeys.VERSION_HASH,
    true,
  );
}

export async function syncQueryFilter(): Promise<void> {
  await syncCompiledSource(
    BRAVE_QUERY_FILTER_URL,
    IrSourceId.BRAVE_QUERY_FILTER,
    QueryFilterRuleKeys.RULES,
    QueryFilterRuleKeys.VERSION_HASH,
    true,
  );
}

// ── ClearURLs.xyz ────────────────────────────────────────────────────

export async function syncClearUrls(): Promise<void> {
  const data = await fetchText(CLEAR_URLS_DATA_URL);
  const remoteHash = (await fetchText(CLEAR_URLS_HASH_URL)).trim().toLowerCase();
  if (remoteHash.length === 0 || contentHash(data) !== remoteHash) {
    throw new Error('ClearURLs hash mismatch');
  }
  const compiled = LimiIrEngine.compileSource(IrSourceId.CLEAR_URLS, data);
  if (compiled.rules.length === 0) {
    throw new Error('ClearURLs rules parse failed or empty');
  }
  PreferencesHelper.setString(ClearUrlsRuleKeys.RULES, data);
  PreferencesHelper.setString(ClearUrlsRuleKeys.VERSION_HASH, remoteHash);
}

// ── Untracker App ────────────────────────────────────────────────────

export async function syncUntracker(): Promise<void> {
  await syncCompiledSource(
    UNTRACKER_RULES_URL,
    IrSourceId.UNTRACKER,
    UntrackerRuleKeys.RULES,
    UntrackerRuleKeys.VERSION_HASH,
    true,
  );
}

async function syncCompiledSource(
  url: string,
  sourceId: string,
  rulesKey: string,
  versionKey: string,
  useGitHubAuth: boolean,
): Promise<void> {
  const body = await fetchText(url, useGitHubAuth ? getStoredGitHubToken() : '');
  const compiled = LimiIrEngine.compileSource(sourceId, body);
  if (compiled.rules.length === 0) {
    throw new Error(`${sourceId} rules parse failed or empty`);
  }
  PreferencesHelper.setString(rulesKey, body);
  PreferencesHelper.setString(versionKey, contentHash(body));
}
