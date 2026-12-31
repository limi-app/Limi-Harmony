import { deviceInfo } from '@kit.BasicServicesKit';

export const BREAKPOINT_MD_VP: number = 600;
export const BREAKPOINT_LG_VP: number = 840;
export const DESKTOP_TITLE_BAR_HEIGHT_VP: number = 56;
export const DEFAULT_DESKTOP_TITLE_BUTTON_AVOID_VP: number = 152;

export function isDesktopDevice(): boolean {
  return deviceInfo.deviceType === '2in1';
}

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

export function computeTitleButtonAvoidRightVp(rightVp: number, widthVp: number): number {
  if (widthVp <= 0) {
    return DEFAULT_DESKTOP_TITLE_BUTTON_AVOID_VP;
  }
  const safeRight = rightVp > 0 ? rightVp : 0;
  return Math.max(132, Math.ceil(safeRight + widthVp + 12));
}

/**
 * Computes the bottom padding inside a `FIT_CONTENT` bindSheet Scroll so its content stays
 * completely clear of the soft keyboard on both `SheetType.BOTTOM` and `SheetType.CENTER`.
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
  @Trace isDesktop: boolean = isDesktopDevice();
  @Trace titleButtonAvoidRightVp: number = isDesktopDevice() ? DEFAULT_DESKTOP_TITLE_BUTTON_AVOID_VP : 0;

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

  updateTitleButtonRect(rightVp: number, widthVp: number): void {
    this.titleButtonAvoidRightVp = computeTitleButtonAvoidRightVp(rightVp, widthVp);
  }
}

export const windowLayout: WindowLayoutState = new WindowLayoutState();
