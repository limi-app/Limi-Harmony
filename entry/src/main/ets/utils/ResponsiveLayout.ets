export const BREAKPOINT_MD_VP: number = 600;
export const BREAKPOINT_LG_VP: number = 840;

export function horizontalMarginForWidthVp(widthVp: number): number {
  if (widthVp >= BREAKPOINT_LG_VP) {
    return 32;
  }
  if (widthVp >= BREAKPOINT_MD_VP) {
    return 24;
  }
  return 16;
}

export function isWideWindowVp(widthVp: number): boolean {
  return widthVp >= BREAKPOINT_MD_VP;
}

/**
 * Computes the bottom padding inside a `FIT_CONTENT` bindSheet Scroll so its content stays
 * completely clear of the soft keyboard on both `SheetType.BOTTOM` and `SheetType.CENTER`.
 *
 * - On `SheetType.BOTTOM`, adding `keyboardHeightVp + 16` lifts the bottom-anchored sheet
 *   above the IME, and `40` reserves home-indicator breathing room when the IME is hidden.
 * - On `SheetType.CENTER`, HarmonyOS keeps `FIT_CONTENT` sheets vertically centered in the
 *   window regardless of `SheetKeyboardAvoidMode`, so when the centered card would overlap
 *   the IME on short/wide screens (e.g. Pura X Max unfolded landscape), adding `2 * overlap + 32`
 *   bottom padding shifts the centered top upward by `overlap + 16` while keeping tall sheets
 *   cleanly centered with `20` vp bottom padding when no overlap occurs.
 */
export function computeSheetBottomPaddingVp(
  isBottomSheet: boolean,
  keyboardHeightVp: number,
  windowHeightVp: number,
  estimatedContentHeightVp: number = 280,
): number {
  if (isBottomSheet) {
    return keyboardHeightVp > 0 ? keyboardHeightVp + 16 : 40;
  }
  if (keyboardHeightVp <= 0) {
    return 20;
  }
  const effectiveWindowHeight = windowHeightVp > 0 ? windowHeightVp : 665;
  const naturalBottomVp = (effectiveWindowHeight + estimatedContentHeightVp) / 2;
  const keyboardTopVp = effectiveWindowHeight - keyboardHeightVp;
  const overlapVp = naturalBottomVp - keyboardTopVp;
  if (overlapVp <= 0) {
    return 20;
  }
  return Math.max(20, Math.min(keyboardHeightVp + 16, Math.ceil(overlapVp * 2 + 32)));
}

@ObservedV2
export class WindowLayoutState {
  @Trace widthVp: number = 360;
  @Trace heightVp: number = 780;
  @Trace horizontalMargin: number = 16;

  updateSizeVp(widthVp: number, heightVp: number): void {
    if (widthVp > 0) {
      this.widthVp = widthVp;
      const nextMargin = horizontalMarginForWidthVp(widthVp);
      if (nextMargin !== this.horizontalMargin) {
        this.horizontalMargin = nextMargin;
      }
    }
    if (heightVp > 0) {
      this.heightVp = heightVp;
    }
  }

  updateFromPx(widthPx: number, heightPx: number, densityPixels: number): void {
    if (densityPixels <= 0) {
      return;
    }
    const nextWidth = widthPx > 0 ? widthPx / densityPixels : 0;
    const nextHeight = heightPx > 0 ? heightPx / densityPixels : 0;
    this.updateSizeVp(nextWidth, nextHeight);
  }
}

export const windowLayout: WindowLayoutState = new WindowLayoutState();
