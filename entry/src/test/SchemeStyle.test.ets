import { describe, expect, it } from '@ohos/hypium';
import {
  hasUrlScheme,
  ensureUrlScheme,
  applyOriginalSchemeStyle,
} from '../main/ets/logic/Rule';

export default function schemeStyleTest() {
  describe('SchemeStyleTest', () => {
    it('hasSchemeHttp', 0, () => {
      expect(hasUrlScheme('http://example.com')).assertTrue();
    });

    it('hasSchemeHttps', 0, () => {
      expect(hasUrlScheme('https://example.com')).assertTrue();
    });

    it('hasSchemeMailto', 0, () => {
      expect(hasUrlScheme('mailto:user@example.com')).assertTrue();
    });

    it('hasSchemeFtp', 0, () => {
      expect(hasUrlScheme('ftp://ftp.example.com')).assertTrue();
    });

    it('noSchemeBareDomain', 0, () => {
      expect(hasUrlScheme('a.com')).assertFalse();
    });

    it('noSchemeWithPath', 0, () => {
      expect(hasUrlScheme('b23.tv/DxrYn0F')).assertFalse();
    });

    it('noSchemeEmail', 0, () => {
      expect(hasUrlScheme('e@a.com')).assertFalse();
    });

    it('noSchemeWithQuery', 0, () => {
      expect(hasUrlScheme('a.com?utm_source=x')).assertFalse();
    });

    it('noSchemeHostWithPort', 0, () => {
      expect(hasUrlScheme('a.com:8080')).assertFalse();
      expect(hasUrlScheme('localhost:3000')).assertFalse();
      expect(hasUrlScheme('intranet:8080')).assertFalse();
      expect(hasUrlScheme('gitlab:3000')).assertFalse();
    });

    it('hasSchemeCustomDeepLink', 0, () => {
      expect(hasUrlScheme('taobao://item.htm?id=1')).assertTrue();
      expect(hasUrlScheme('myapp:deep/path')).assertTrue();
      expect(hasUrlScheme('wechat://profile')).assertTrue();
    });

    it('hasSchemeTel', 0, () => {
      expect(hasUrlScheme('tel:+8613800138000')).assertTrue();
    });

    it('hasSchemeData', 0, () => {
      expect(hasUrlScheme('data:text/plain,hello')).assertTrue();
    });

    it('ensureSchemeAddsHttp', 0, () => {
      expect(ensureUrlScheme('a.com')).assertEqual('http://a.com');
    });

    it('ensureSchemeKeepsHttp', 0, () => {
      expect(ensureUrlScheme('http://a.com')).assertEqual('http://a.com');
    });

    it('ensureSchemeKeepsHttps', 0, () => {
      expect(ensureUrlScheme('https://a.com')).assertEqual('https://a.com');
    });

    it('ensureSchemeKeepsMailto', 0, () => {
      expect(ensureUrlScheme('mailto:user@example.com')).assertEqual('mailto:user@example.com');
    });

    it('ensureSchemeAddsHttpToB23tv', 0, () => {
      expect(ensureUrlScheme('b23.tv/DxrYn0F')).assertEqual('http://b23.tv/DxrYn0F');
    });

    it('ensureSchemeKeepsCustomDeepLink', 0, () => {
      expect(ensureUrlScheme('taobao://item.htm?id=1')).assertEqual('taobao://item.htm?id=1');
      expect(ensureUrlScheme('myapp:deep/path')).assertEqual('myapp:deep/path');
    });

    it('ensureSchemeKeepsTel', 0, () => {
      expect(ensureUrlScheme('tel:+8613800138000')).assertEqual('tel:+8613800138000');
    });

    it('stripHttpWhenNoOriginalScheme', 0, () => {
      expect(applyOriginalSchemeStyle('http://a.com', false)).assertEqual('a.com');
    });

    it('stripHttpsWhenNoOriginalScheme', 0, () => {
      expect(applyOriginalSchemeStyle('https://www.bilibili.com/video/BV1', false))
        .assertEqual('www.bilibili.com/video/BV1');
    });

    it('keepHttpWhenOriginalHadScheme', 0, () => {
      expect(applyOriginalSchemeStyle('http://a.com', true)).assertEqual('http://a.com');
    });

    it('keepHttpsWhenOriginalHadScheme', 0, () => {
      expect(applyOriginalSchemeStyle('https://a.com', true)).assertEqual('https://a.com');
    });

    it('b23tvGetsHttpSchemeForRedirect', 0, () => {
      const input = 'b23.tv/DxrYn0F';
      const hadScheme = hasUrlScheme(input);
      const ensured = ensureUrlScheme(input);
      expect(ensured).assertEqual('http://b23.tv/DxrYn0F');
      expect(hadScheme).assertFalse();
      const redirectTarget = 'https://www.bilibili.com/video/BV1xxx';
      const result = applyOriginalSchemeStyle(redirectTarget, hadScheme);
      expect(result).assertEqual('www.bilibili.com/video/BV1xxx');
    });
  });
}
