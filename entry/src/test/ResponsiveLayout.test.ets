import { describe, expect, it } from '@ohos/hypium';
import {
  computeSheetBottomPaddingVp,
  computeTitleButtonAvoidRightVp,
  DEFAULT_DESKTOP_TITLE_BUTTON_AVOID_VP,
  horizontalMarginForWidthVp,
  isWideWindowVp,
} from '../main/ets/utils/ResponsiveLayout';

export default function responsiveLayoutTest() {
  describe('ResponsiveLayoutTest', () => {
    it('mapsWidthBreakpointsToHarmonyMargins', 0, () => {
      // Mate 90 Pro (~388vp) and Pura X Max folded (~460vp) -> SM (16vp)
      expect(horizontalMarginForWidthVp(388)).assertEqual(16);
      expect(horizontalMarginForWidthVp(460)).assertEqual(16);
      expect(horizontalMarginForWidthVp(599)).assertEqual(16);
      // Pura X Max unfolded portrait (~665vp) -> MD (24vp)
      expect(horizontalMarginForWidthVp(600)).assertEqual(24);
      expect(horizontalMarginForWidthVp(665)).assertEqual(24);
      expect(horizontalMarginForWidthVp(839)).assertEqual(24);
      // Pura X Max unfolded landscape (~940vp) -> LG (32vp)
      expect(horizontalMarginForWidthVp(840)).assertEqual(32);
      expect(horizontalMarginForWidthVp(940)).assertEqual(32);
    });

    it('detectsWideWindowThreshold', 0, () => {
      expect(isWideWindowVp(460)).assertFalse();
      expect(isWideWindowVp(599)).assertFalse();
      expect(isWideWindowVp(600)).assertTrue();
      expect(isWideWindowVp(940)).assertTrue();
    });

    it('computesDesktopTitleButtonAvoidance', 0, () => {
      expect(computeTitleButtonAvoidRightVp(0, 0)).assertEqual(DEFAULT_DESKTOP_TITLE_BUTTON_AVOID_VP);
      expect(computeTitleButtonAvoidRightVp(16, 128)).assertEqual(156);
      expect(computeTitleButtonAvoidRightVp(8, 100)).assertEqual(132);
    });

    it('computesSheetBottomPaddingAcrossBottomAndCenterSheets', 0, () => {
      // Bottom sheet: home-indicator 40vp when closed, keyboard + 16vp when open
      expect(computeSheetBottomPaddingVp(true, 0, 672, 280)).assertEqual(40);
      expect(computeSheetBottomPaddingVp(true, 297, 672, 280)).assertEqual(313);

      // Center sheet on Pura X Max unfolded landscape (665vp height, 297vp keyboard)
      const landscapePad = computeSheetBottomPaddingVp(false, 297, 665, 280);
      expect(landscapePad).assertEqual(241);
      // Center sheet on Pura X Max unfolded portrait (940vp height, 300vp keyboard): no overlap
      expect(computeSheetBottomPaddingVp(false, 300, 940, 280)).assertEqual(20);
      // Center sheet closed: compact 20vp bottom padding
      expect(computeSheetBottomPaddingVp(false, 0, 665, 280)).assertEqual(20);
    });
  });
}
