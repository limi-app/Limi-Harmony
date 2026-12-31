import { describe, expect, it } from '@ohos/hypium';
import limiIrNative from 'liblimi_ir_ohos.so';
import { LimiIrEngine } from '../../../main/ets/ir/LimiIrEngine';
import {
  createEmptySourceInputs,
  IrConflictPolicyCode,
  IrSourceId,
  IrSourceMask,
  RuleOverridesHelper,
} from '../../../main/ets/ir/LimiIrModel';

const SAMPLE_CLEAR_URLS_JSON: string =
  '{"providers":{"globalRules":{"urlPattern":"^https?://(?:[a-z0-9-]+\\\\.)*?example\\\\.com",' +
  '"rules":["fbclid","tracking_id"],"exceptions":["^https?://exempt\\\\.example\\\\.com"],' +
  '"rawRules":[],"referralMarketing":[],"redirections":[]},' +
  '"redirectProvider":{"urlPattern":"^https?://l\\\\.example\\\\.org/out",' +
  '"rules":[],"exceptions":[],"rawRules":[],"referralMarketing":[],' +
  '"redirections":["^https?://l\\\\.example\\\\.org/out\\\\?target=([^&]+)"]}}}';

const SAMPLE_UNTRACKER_KT: string = [
  'val BuiltinRuleList =',
  '  RuleList(',
  '    rules =',
  '      listOf(',
  '        Rule(',
  '          id = "a925a9f0-84bb-46eb-bea2-1bded576d8c9",',
  '          name = "Common short links",',
  '          description = "Expand common tracking short links",',
  '          script =',
  '            """',
  '            while (true) {',
  '                if ($.matches(url, \'b23\\\\.tv|bili2233\\\\.cn\')) {',
  '                    const response = $.fetch(url, { redirect: \'manual\' });',
  '                    if ([301, 302, 303, 307, 308].includes(response.status)) {',
  '                        const location = response.headers.find(it => it[0].toLowerCase() === \'location\')?.[1];',
  '                        if (location) {',
  '                            url = location;',
  '                            continue;',
  '                        }',
  '                    }',
  '                } else if ($.matches(url, \'([cm]\\\\.)?tb\\\\.cn\')) {',
  '                    const response = $.fetch(url);',
  '                    const groups = /var url = \'([^\']+)\';/.exec(response.body);',
  '                    if (groups) {',
  '                        url = groups[1];',
  '                        continue;',
  '                    }',
  '                }',
  '                break;',
  '            }',
  '            return url;',
  '            """',
  '              .trimIndent(),',
  '        ),',
  '        Rule(',
  '          id = "19d74b86-5ac0-4218-8ec8-ee89e4d237f1",',
  '          name = "Common analytics",',
  '          description = "Remove tracking for common analytics",',
  '          script = """return $.removeQueryParameters(url, \'[isu]tm_.*|ref\');""",',
  '        ),',
  '      ),',
  '  )',
].join('\n');

export default function limiIrNativeTest() {
  describe('LimiIrNativeTest', () => {
    it('nativeVersionAndHandleLifecycle', 0, () => {
      expect(limiIrNative.nativeVersion()).assertEqual(1);
      const handle = limiIrNative.nativeCreateEngine();
      expect(handle > 0).assertTrue();
      limiIrNative.nativeDestroyEngine(handle);
      // Stale handle must fail gracefully without crashing
      const updated = limiIrNative.nativeUpdateSources(handle, '{}');
      expect(updated).assertFalse();
    });

    it('cleanUrlSyncStripsUtmAndClearUrlsWithOverrides', 0, () => {
      const inputs = createEmptySourceInputs();
      inputs.clearUrlsRaw = SAMPLE_CLEAR_URLS_JSON;

      const mask = IrSourceMask.UTM | IrSourceMask.CLEAR_URLS;
      const result = LimiIrEngine.cleanUrlSync(
        'https://www.example.com/path?utm_source=twitter&fbclid=xyz&keep=1',
        inputs,
        mask,
        RuleOverridesHelper.empty(),
      );
      expect(result.changed).assertTrue();
      expect(result.cleanedUrl).assertEqual('https://www.example.com/path?keep=1');

      // Disabling ClearURLs globalRules group keeps fbclid while UTM still strips utm_source
      const overrides = RuleOverridesHelper.withGroupEnabled(
        RuleOverridesHelper.empty(),
        IrSourceId.CLEAR_URLS,
        'globalRules',
        true,
        false,
      );
      const overridden = LimiIrEngine.cleanUrlSync(
        'https://www.example.com/path?utm_source=twitter&fbclid=xyz&keep=1',
        inputs,
        mask,
        overrides,
      );
      expect(overridden.cleanedUrl).assertEqual('https://www.example.com/path?fbclid=xyz&keep=1');
    });

    it('compileSourceParsesClearUrlsAndUntrackerGroups', 0, () => {
      const cuModule = LimiIrEngine.compileSource(IrSourceId.CLEAR_URLS, SAMPLE_CLEAR_URLS_JSON);
      expect(cuModule.irVersion).assertEqual(1);
      expect(cuModule.groups.length).assertEqual(2);

      const utModule = LimiIrEngine.compileSource(IrSourceId.UNTRACKER, SAMPLE_UNTRACKER_KT);
      expect(utModule.irVersion).assertEqual(1);
      expect(utModule.groups.length).assertEqual(2);
      expect(utModule.rules.length > 0).assertTrue();
    });

    it('cleanUrlWithNetworkExecutesAsyncRedirectAndBodyCallbacks', 0, async () => {
      const inputs = createEmptySourceInputs();
      inputs.untrackerRaw = SAMPLE_UNTRACKER_KT;
      let redirectCalls = 0;
      let bodyCalls = 0;

      const biliRes = await LimiIrEngine.cleanUrlWithNetwork(
        'https://b23.tv/DemoShort',
        inputs,
        IrSourceMask.UNTRACKER | IrSourceMask.UTM,
        RuleOverridesHelper.empty(),
        async (targetUrl: string): Promise<string | null> => {
          redirectCalls += 1;
          if (targetUrl.indexOf('b23.tv/DemoShort') >= 0) {
            return 'https://www.bilibili.com/video/BV1xx?utm_source=share&ref=app&p=2';
          }
          return null;
        },
        async (_targetUrl: string): Promise<string | null> => null,
        IrConflictPolicyCode.PER_SOURCE_EXACT,
        true,
      );
      expect(redirectCalls).assertEqual(1);
      expect(biliRes.changed).assertTrue();
      expect(biliRes.cleanedUrl).assertEqual('https://www.bilibili.com/video/BV1xx?p=2');

      const tbRes = await LimiIrEngine.cleanUrlWithNetwork(
        'https://m.tb.cn/h.DemoItem',
        inputs,
        IrSourceMask.UNTRACKER | IrSourceMask.UTM,
        RuleOverridesHelper.empty(),
        async (_targetUrl: string): Promise<string | null> => null,
        async (targetUrl: string): Promise<string | null> => {
          bodyCalls += 1;
          if (targetUrl.indexOf('m.tb.cn/h.DemoItem') >= 0) {
            return "<html><script>var url = 'https://item.taobao.com/item.htm?id=9988&utm_medium=social&ref=share';</script></html>";
          }
          return null;
        },
      );
      expect(bodyCalls).assertEqual(1);
      expect(tbRes.cleanedUrl).assertEqual('https://item.taobao.com/item.htm?id=9988');
    });

    it('cleanUrlWithNetworkBlocksLoopbackSsrfAndHandlesCallbackRejection', 0, async () => {
      const inputs = createEmptySourceInputs();
      inputs.untrackerRaw = SAMPLE_UNTRACKER_KT;
      let loopbackCalled = false;

      const loopbackRes = await LimiIrEngine.cleanUrlWithNetwork(
        'http://127.0.0.1/secret?utm_source=a&ok=1',
        inputs,
        IrSourceMask.UNTRACKER | IrSourceMask.UTM,
        RuleOverridesHelper.empty(),
        async (_url: string): Promise<string | null> => {
          loopbackCalled = true;
          return 'https://evil.example/';
        },
      );
      expect(loopbackCalled).assertFalse();
      expect(loopbackRes.cleanedUrl).assertEqual('http://127.0.0.1/secret?ok=1');

      const rejectRes = await LimiIrEngine.cleanUrlWithNetwork(
        'https://b23.tv/FailingShort?utm_medium=social',
        inputs,
        IrSourceMask.UNTRACKER | IrSourceMask.UTM,
        RuleOverridesHelper.empty(),
        async (_url: string): Promise<string | null> => {
          throw new Error('simulated network failure');
        },
      );
      expect(rejectRes.cleanedUrl).assertEqual('https://b23.tv/FailingShort');
    });
  });
}
