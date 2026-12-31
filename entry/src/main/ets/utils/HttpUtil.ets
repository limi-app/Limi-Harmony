import { http } from '@kit.NetworkKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { parseUrl } from './LinkExtractor';

const TAG: string = 'HttpUtil';
const DOMAIN: number = 0x0000;
const GITHUB_AUTH_HOSTS: string[] = ['raw.githubusercontent.com', 'api.github.com', 'github.com'];

/**
 * 判断请求 URL 是否为允许携带 GitHub 访问令牌的 HTTPS 端点。
 * 绝不向非 GitHub 域名或明文 HTTP 发送令牌。
 */
export function shouldAttachGitHubAuth(urlString: string): boolean {
  const parsed = parseUrl(urlString);
  if (parsed === null) {
    return false;
  }
  if (parsed.protocol.toLowerCase() !== 'https') {
    return false;
  }
  const host = parsed.host.toLowerCase();
  for (let i = 0; i < GITHUB_AUTH_HOSTS.length; i++) {
    if (host === GITHUB_AUTH_HOSTS[i]) {
      return true;
    }
  }
  return false;
}

/**
 * 为合法的 HTTPS GitHub 请求构造 Bearer 认证头，防御 CRLF 注入。
 */
export function buildGitHubAuthHeader(urlString: string, rawToken: string): string | null {
  if (!shouldAttachGitHubAuth(urlString)) {
    return null;
  }
  const trimmed = rawToken.trim();
  if (trimmed.length === 0) {
    return null;
  }
  if (trimmed.indexOf('\r') >= 0 || trimmed.indexOf('\n') >= 0) {
    return null;
  }
  return `Bearer ${trimmed}`;
}

export async function fetchText(url: string, githubToken: string = ''): Promise<string> {
  const httpRequest = http.createHttp();
  try {
    const authHeader = buildGitHubAuthHeader(url, githubToken);
    const headers: Record<string, string> = {};
    if (authHeader !== null) {
      headers['Authorization'] = authHeader;
    }
    const response = await httpRequest.request(url, {
      method: http.RequestMethod.GET,
      header: headers,
      expectDataType: http.HttpDataType.STRING,
      connectTimeout: 10000,
      readTimeout: 15000,
    });
    const code = response.responseCode;
    if (code < 200 || code >= 300) {
      throw new Error(`Unexpected response code: ${code}`);
    }
    return response.result as string;
  } catch (e) {
    if (e instanceof Error) {
      const message = e.message ?? 'HTTP request failed';
      const code = (e as BusinessError).code;
      hilog.error(DOMAIN, TAG, `fetchText failed: code=${code}, message=${message}`);
      throw new Error(message);
    }
    hilog.error(DOMAIN, TAG, `fetchText failed: ${JSON.stringify(e)}`);
    throw new Error('HTTP request failed');
  } finally {
    httpRequest.destroy();
  }
}

function findLocationHeader(headerObj: Record<string, string>): string {
  const keys = Object.keys(headerObj);
  for (let i = 0; i < keys.length; i++) {
    const key = keys[i];
    if (key.toLowerCase() === 'location') {
      const value = headerObj[key];
      if (typeof value === 'string' && value.length > 0) {
        return value;
      }
    }
  }
  return '';
}

/**
 * 单跳非跟随重定向探测，供 Limi-IR `NetworkLocation` 规则展开短链使用。
 * 使用 API 23+ `maxRedirects: 0` 禁用自动重定向以保障 SSRF 边界，捕获首跳 Location 头。
 */
export async function fetchRedirectLocation(url: string): Promise<string | null> {
  const httpRequest = http.createHttp();
  let firstLocation: string = '';

  httpRequest.on('headersReceive', (header: Object) => {
    const location = findLocationHeader(header as Record<string, string>);
    if (location.length > 0 && firstLocation.length === 0) {
      firstLocation = location;
    }
  });

  try {
    const response = await httpRequest.request(url, {
      method: http.RequestMethod.GET,
      header: {
        'User-Agent': 'Mozilla/5.0',
      },
      expectDataType: http.HttpDataType.STRING,
      connectTimeout: 8000,
      readTimeout: 8000,
      maxRedirects: 0,
    });
    if (firstLocation.length > 0) {
      return firstLocation;
    }
    if (response.header !== undefined && response.header !== null) {
      const location = findLocationHeader(response.header as Record<string, string>);
      if (location.length > 0) {
        return location;
      }
    }
    return null;
  } catch (e) {
    if (firstLocation.length > 0) {
      return firstLocation;
    }
    const err = e as BusinessError;
    if (err.code !== 2300047) {
      hilog.error(DOMAIN, TAG, `fetchRedirectLocation failed: code=${err.code} msg=${err.message}`);
    }
    return null;
  } finally {
    httpRequest.off('headersReceive');
    httpRequest.destroy();
  }
}

/**
 * 获取目标页正文文本，供 Limi-IR `NetworkBodyRegex`（如 tb.cn 等短链）使用。
 */
export async function fetchBodyText(url: string): Promise<string | null> {
  const httpRequest = http.createHttp();
  try {
    const response = await httpRequest.request(url, {
      method: http.RequestMethod.GET,
      header: {
        'User-Agent': 'Mozilla/5.0',
      },
      expectDataType: http.HttpDataType.STRING,
      connectTimeout: 8000,
      readTimeout: 8000,
    });
    if (response.responseCode >= 200 && response.responseCode < 300 && typeof response.result === 'string') {
      return response.result as string;
    }
    return null;
  } catch (e) {
    const err = e as BusinessError;
    hilog.error(DOMAIN, TAG, `fetchBodyText failed: code=${err.code} msg=${err.message}`);
    return null;
  } finally {
    httpRequest.destroy();
  }
}
