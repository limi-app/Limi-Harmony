import { RuleConfig } from '../data/rules/RuleConfig';
import { IrPreferenceKeys, LimiIrEngine } from '../ir/LimiIrEngine';
import { GITHUB_TOKEN_KEY } from './rules/cloud/CloudRuleRepository';
import { fetchBodyText, fetchRedirectLocation } from '../utils/HttpUtil';
import { extractUrlList } from '../utils/LinkExtractor';
import { PreferencesHelper } from '../utils/PreferencesHelper';

export class RuleIds {
  static readonly UTM_PARAMS: string = 'utm_params_rules';
  static readonly UTM_PARAMS_ENHANCED: string = 'utm_params_enhanced_rules';
  static readonly FIREFOX_QUERY_STRIPPING: string = 'firefox_query_stripping_rules';
  static readonly BRAVE_CLEAN_URLS: string = 'brave_clean_urls_rules';
  static readonly BRAVE_DEBOUNCE: string = 'brave_debounce_rules';
  static readonly BRAVE_QUERY_FILTER: string = 'brave_query_filter_rules';
  static readonly CLEAR_URLS: string = 'clear_urls_rules';
  static readonly UNTRACKER: string = 'untracker_rules';
  static readonly RULE_OVERRIDES: string = IrPreferenceKeys.RULE_OVERRIDES;
  static readonly INCOGNITO_MODE: string = 'incognito_mode';
  static readonly GITHUB_TOKEN: string = GITHUB_TOKEN_KEY;
}

const URL_SCHEME_REGEX: RegExp = new RegExp('^[a-zA-Z][a-zA-Z0-9+.-]*$');

/**
 * 判断链接是否自带协议头。
 * candidate 须符合 RFC 3986 scheme 语法（字母开头，仅含字母数字 +.−）。
 * 排除 host:port 形式（如 a.com:8080、localhost:3000、intranet:8080）：
 * - candidate 含 "."（域名形态）
 * - ":" 后为纯数字（端口号形态）
 */
export function hasUrlScheme(urlString: string): boolean {
  const colonIndex = urlString.indexOf(':');
  if (colonIndex <= 0) {
    return false;
  }
  const candidate = urlString.substring(0, colonIndex);
  if (!URL_SCHEME_REGEX.test(candidate)) {
    return false;
  }
  if (candidate.indexOf('.') >= 0) {
    return false;
  }
  const afterColon = urlString.substring(colonIndex + 1);
  if (isDigitsOnly(afterColon)) {
    return false;
  }
  return true;
}

function isDigitsOnly(s: string): boolean {
  if (s.length === 0) {
    return false;
  }
  for (let i = 0; i < s.length; i++) {
    const code = s.charCodeAt(i);
    if (code < 48 || code > 57) {
      return false;
    }
  }
  return true;
}

/**
 * 为不带协议的链接补全 http://，确保 HTTP 请求与 URL 解析正常工作
 */
export function ensureUrlScheme(urlString: string): string {
  return hasUrlScheme(urlString) ? urlString : 'http://' + urlString;
}

/**
 * 保持用户链接原样式：原链接不带协议头时，去掉补全的 http(s):// 前缀
 */
export function applyOriginalSchemeStyle(result: string, hadScheme: boolean): string {
  if (hadScheme) {
    return result;
  }
  if (result.startsWith('https://')) {
    return result.substring('https://'.length);
  }
  if (result.startsWith('http://')) {
    return result.substring('http://'.length);
  }
  return result;
}

function loadCurrentRuleConfig(): RuleConfig {
  const config = new RuleConfig();
  config.UTMParams = PreferencesHelper.getBoolean(RuleIds.UTM_PARAMS, true);
  config.UTMParamsEnhanced = PreferencesHelper.getBoolean(RuleIds.UTM_PARAMS_ENHANCED, false);
  config.firefoxQueryStripping = PreferencesHelper.getBoolean(RuleIds.FIREFOX_QUERY_STRIPPING, false);
  config.braveCleanUrls = PreferencesHelper.getBoolean(RuleIds.BRAVE_CLEAN_URLS, false);
  config.braveDebounce = PreferencesHelper.getBoolean(RuleIds.BRAVE_DEBOUNCE, false);
  config.braveQueryFilter = PreferencesHelper.getBoolean(RuleIds.BRAVE_QUERY_FILTER, false);
  config.clearUrls = PreferencesHelper.getBoolean(RuleIds.CLEAR_URLS, false);
  config.untracker = PreferencesHelper.getBoolean(RuleIds.UNTRACKER, false);
  return config;
}

export async function processUrl(urlString: string): Promise<string> {
  const ruleConfig = loadCurrentRuleConfig();
  const activeMask = LimiIrEngine.activeMaskFromConfig(ruleConfig);
  const inputs = LimiIrEngine.loadCurrentInputs();
  const overrides = LimiIrEngine.loadRuleOverrides();

  const cleanResult = await LimiIrEngine.cleanUrlWithNetwork(
    urlString,
    inputs,
    activeMask,
    overrides,
    (url: string): Promise<string | null> => fetchRedirectLocation(url),
    (url: string): Promise<string | null> => fetchBodyText(url),
  );
  return cleanResult.cleanedUrl.length > 0 ? cleanResult.cleanedUrl : urlString;
}

export interface ProcessLinksResult {
  processedText: string;
  processedUrlList: string[];
  isEmpty: boolean;
  isNotHasUrls: boolean;
}

export async function processLinksInText(text: string): Promise<ProcessLinksResult> {
  if (text.length === 0) {
    const emptyRes: ProcessLinksResult = {
      processedText: '',
      processedUrlList: [],
      isEmpty: true,
      isNotHasUrls: false,
    };
    return emptyRes;
  }

  const urls = extractUrlList(text, true, false);
  if (urls.length === 0) {
    const noUrlRes: ProcessLinksResult = {
      processedText: text,
      processedUrlList: [],
      isEmpty: false,
      isNotHasUrls: true,
    };
    return noUrlRes;
  }

  const processedUrlList: string[] = [];
  let resultText = text;
  for (let i = 0; i < urls.length; i++) {
    const processed = await processUrl(urls[i]);
    processedUrlList.push(processed);
    resultText = resultText.replaceAll(urls[i], processed);
  }
  const res: ProcessLinksResult = {
    processedText: resultText,
    processedUrlList: processedUrlList,
    isEmpty: false,
    isNotHasUrls: false,
  };
  return res;
}
