import { describe, expect, it } from '@ohos/hypium';
import {
  IrRuleGroupInfo,
  IrSourceId,
  RuleOverridesHelper,
} from '../main/ets/ir/LimiIrModel';
import {
  buildGitHubAuthHeader,
  shouldAttachGitHubAuth,
} from '../main/ets/utils/HttpUtil';
import {
  parseFirefoxQueryStrippingRecords,
} from '../main/ets/logic/rules/cloud/CloudRuleRepository';

export default function limiIrModelTest() {
  describe('LimiIrModelTest', () => {
    it('overridesToggleDefaultOnGroup', 0, () => {
      const empty = RuleOverridesHelper.empty();
      expect(RuleOverridesHelper.isGroupEnabled(empty, IrSourceId.CLEAR_URLS, 'bilibili', true)).assertTrue();

      const disabled = RuleOverridesHelper.withGroupEnabled(empty, IrSourceId.CLEAR_URLS, 'bilibili', true, false);
      expect(RuleOverridesHelper.isGroupEnabled(disabled, IrSourceId.CLEAR_URLS, 'bilibili', true)).assertFalse();
      expect(disabled.disabledGroups.length).assertEqual(1);
      expect(disabled.disabledGroups[0]).assertEqual('clear_urls:bilibili');

      const reEnabled = RuleOverridesHelper.withGroupEnabled(disabled, IrSourceId.CLEAR_URLS, 'bilibili', true, true);
      expect(RuleOverridesHelper.isGroupEnabled(reEnabled, IrSourceId.CLEAR_URLS, 'bilibili', true)).assertTrue();
      expect(reEnabled.disabledGroups.length).assertEqual(0);
    });

    it('overridesToggleDefaultOffGroup', 0, () => {
      const empty = RuleOverridesHelper.empty();
      expect(RuleOverridesHelper.isGroupEnabled(empty, IrSourceId.UNTRACKER, 'opt_in', false)).assertFalse();

      const enabled = RuleOverridesHelper.withGroupEnabled(empty, IrSourceId.UNTRACKER, 'opt_in', false, true);
      expect(RuleOverridesHelper.isGroupEnabled(enabled, IrSourceId.UNTRACKER, 'opt_in', false)).assertTrue();
      expect(enabled.enabledDefaultOffGroups.length).assertEqual(1);
      expect(enabled.enabledDefaultOffGroups[0]).assertEqual('untracker:opt_in');

      const roundTripped = RuleOverridesHelper.decode(RuleOverridesHelper.encode(enabled));
      expect(RuleOverridesHelper.isGroupEnabled(roundTripped, IrSourceId.UNTRACKER, 'opt_in', false)).assertTrue();
    });

    it('overridesBatchAndResetOnlyTargetSource', 0, () => {
      const groups: IrRuleGroupInfo[] = [
        {
          sourceId: IrSourceId.UNTRACKER,
          groupKey: 'bilibili',
          name: 'Bilibili',
          description: '',
          defaultEnabled: true,
          ruleCount: 2,
          supported: true,
        },
        {
          sourceId: IrSourceId.UNTRACKER,
          groupKey: 'unsupported_group',
          name: 'Unsupported',
          description: '',
          defaultEnabled: true,
          ruleCount: 0,
          supported: false,
        },
        {
          sourceId: IrSourceId.UNTRACKER,
          groupKey: 'opt_in',
          name: 'Opt-in',
          description: '',
          defaultEnabled: false,
          ruleCount: 1,
          supported: true,
        },
      ];
      let ov = RuleOverridesHelper.withGroupEnabled(
        RuleOverridesHelper.empty(),
        IrSourceId.CLEAR_URLS,
        'globalRules',
        true,
        false,
      );
      ov = RuleOverridesHelper.setAllGroupsForSource(ov, groups, false);
      expect(RuleOverridesHelper.isGroupEnabled(ov, IrSourceId.UNTRACKER, 'bilibili', true)).assertFalse();
      expect(RuleOverridesHelper.isGroupEnabled(ov, IrSourceId.UNTRACKER, 'opt_in', false)).assertFalse();
      // Unsupported group untouched
      expect(ov.disabledGroups.indexOf('untracker:unsupported_group') < 0).assertTrue();

      const reset = RuleOverridesHelper.resetSource(ov, IrSourceId.UNTRACKER);
      expect(RuleOverridesHelper.isGroupEnabled(reset, IrSourceId.UNTRACKER, 'bilibili', true)).assertTrue();
      // ClearURLs override preserved
      expect(RuleOverridesHelper.isGroupEnabled(reset, IrSourceId.CLEAR_URLS, 'globalRules', true)).assertFalse();
    });

    it('overridesDecodeMalformedSafely', 0, () => {
      const decoded = RuleOverridesHelper.decode('not-valid-json');
      expect(decoded.disabledGroups.length).assertEqual(0);
      expect(decoded.enabledDefaultOffGroups.length).assertEqual(0);
    });

    it('githubAuthScopedToHttpsGitHubHostsOnly', 0, () => {
      expect(shouldAttachGitHubAuth('https://raw.githubusercontent.com/zhanghai/Untracker/master/file.kt')).assertTrue();
      expect(shouldAttachGitHubAuth('https://api.github.com/repos/limi-app/Limi-IR')).assertTrue();
      expect(shouldAttachGitHubAuth('https://github.com/limi-app/Limi-Harmony')).assertTrue();

      expect(shouldAttachGitHubAuth('http://raw.githubusercontent.com/a/b')).assertFalse();
      expect(shouldAttachGitHubAuth('https://rules1.clearurls.xyz/data.minify.json')).assertFalse();
      expect(shouldAttachGitHubAuth('https://evil-github.com/x')).assertFalse();
      expect(shouldAttachGitHubAuth('https://raw.githubusercontent.com.evil.com/x')).assertFalse();
      expect(shouldAttachGitHubAuth('https://raw.githubusercontent.com@evil.com/x')).assertFalse();
    });

    it('githubAuthHeaderRejectsEmptyAndCrlf', 0, () => {
      const url = 'https://raw.githubusercontent.com/brave/adblock-lists/master/brave-lists/clean-urls.json';
      expect(buildGitHubAuthHeader(url, '  ghp_secret123  ')).assertEqual('Bearer ghp_secret123');
      expect(buildGitHubAuthHeader(url, '   ')).assertNull();
      expect(buildGitHubAuthHeader(url, 'ghp_abc\r\nX-Evil: 1')).assertNull();
      expect(buildGitHubAuthHeader('https://example.com/a', 'ghp_secret123')).assertNull();
    });

    it('parseFirefoxQueryStrippingRecordsMergesAndDeduplicates', 0, () => {
      const body =
        '{"data":[{"last_modified":1700000001000,"stripList":["gclid","fbclid"],"allowList":["googleadservices.com"]},' +
        '{"last_modified":1700000009000,"stripList":["fbclid","mc_eid"],"allowList":["googleadservices.com","example.org"]}]}';
      const parsed = parseFirefoxQueryStrippingRecords(body);
      expect(parsed.lastModified).assertEqual(1700000009000);
      expect(parsed.stripList.length).assertEqual(3);
      expect(parsed.allowList.length).assertEqual(2);
    });
  });
}
