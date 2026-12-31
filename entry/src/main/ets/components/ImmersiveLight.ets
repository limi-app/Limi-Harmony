import { deviceInfo } from '@kit.BasicServicesKit';
import { uiMaterial } from '@kit.ArkUI';
import { hdsEffect } from '@kit.UIDesignKit';
import { isDesktopDevice } from '../utils/ResponsiveLayout';

export function createLightFadeInAnimation(): AnimateParam {
  const param: AnimateParam = {
    duration: 110,
    curve: Curve.EaseOut,
  };
  return param;
}

export function createLightFadeOutAnimation(): AnimateParam {
  const param: AnimateParam = {
    duration: 280,
    curve: Curve.EaseOut,
  };
  return param;
}

export function buildPointLightGradient(
  centerX: number,
  centerY: number,
  surfaceWidth: number,
  emphasized: boolean
): RadialGradientOptions {
  const radius = Math.max(surfaceWidth * 0.68, 100);
  const colors: Array<[ResourceColor, number]> = emphasized
    ? [
      ['#B8FFFFFF', 0.0],
      ['#66FFFFFF', 0.34],
      ['#1FFFFFFF', 0.68],
      ['#00FFFFFF', 1.0],
    ]
    : [
      ['#FFFFFFFF', 0.0],
      ['#D9FFFFFF', 0.30],
      ['#66FFFFFF', 0.62],
      ['#00FFFFFF', 1.0],
    ];
  const options: RadialGradientOptions = {
    center: [centerX, centerY],
    radius: radius,
    colors: colors,
    repeating: false,
  };
  return options;
}

export function createPressHaloShadow(isPressed: boolean, emphasized: boolean): ShadowOptions {
  const shadow: ShadowOptions = {
    radius: isPressed ? 12 : 0,
    color: isPressed ? (emphasized ? '#330A59F7' : '#14000000') : '#00000000',
    offsetX: 0,
    offsetY: isPressed ? 2 : 0,
  };
  return shadow;
}

export function createPressPointLightEffect(isPressed: boolean, emphasized: boolean): VisualEffect {
  const builder = new hdsEffect.HdsEffectBuilder();
  if (canIUse('SystemCapability.UIDesign.HDSComponent.Core')) {
    const lightOptions: hdsEffect.PointLightOptions = {
      color: Color.White,
      intensity: isPressed ? (emphasized ? 0.65 : 0.9) : 0,
      height: 44,
      bloom: isPressed ? 0.45 : 0,
    };
    const pointLightEffect: hdsEffect.PointLightEffect = {
      sourceType: isPressed
        ? hdsEffect.PointLightSourceType.BRIGHT
        : hdsEffect.PointLightSourceType.NONE,
      illuminatedType: hdsEffect.PointLightIlluminatedType.BORDER_CONTENT,
      options: lightOptions,
    };
    builder.pointLight(pointLightEffect);
  }
  return builder.buildEffect();
}

export function uiMaterialSupported(): boolean {
  return deviceInfo.apiAvailable('26.0.0');
}

export function immersiveStateEnabled(): boolean {
  if (deviceInfo.apiAvailable('26.0.0')) {
    return uiMaterial.isImmersiveMaterialSupported() &&
      uiMaterial.getMaterialInfo().state !== uiMaterial.MaterialState.DISABLE;
  }
  return false;
}

export function applySheetMaterial(options: SheetOptions): SheetOptions {
  if (options.keyboardAvoidMode === undefined) {
    options.keyboardAvoidMode = SheetKeyboardAvoidMode.NONE;
  }
  if (isDesktopDevice() && options.preferType === undefined) {
    options.preferType = SheetType.CENTER;
  }
  if (deviceInfo.apiAvailable('26.0.0')) {
    if (immersiveStateEnabled()) {
      const materialOptions: uiMaterial.ImmersiveOptions = {
        style: uiMaterial.ImmersiveStyle.ULTRA_THICK,
      };
      options.systemMaterial = new uiMaterial.ImmersiveMaterial(materialOptions);
    }
  }
  return options;
}

export function createToggleMaterial(): uiMaterial.Material | undefined {
  if (deviceInfo.apiAvailable('26.0.0')) {
    if (immersiveStateEnabled()) {
      const options: uiMaterial.ImmersiveOptions = {
        interactive: true,
        lightEffect: { color: Color.White },
      };
      return new uiMaterial.ImmersiveMaterial(options);
    }
  }
  return undefined;
}

export function createTitleBarSearchMaterial(): uiMaterial.Material | undefined {
  return createTitleBarSurfaceMaterial(true);
}

export function createTitleBarSurfaceMaterial(interactive: boolean = true): uiMaterial.Material | undefined {
  if (deviceInfo.apiAvailable('26.0.0')) {
    if (immersiveStateEnabled()) {
      const options: uiMaterial.ImmersiveOptions = {
        style: uiMaterial.ImmersiveStyle.THIN,
        interactive: interactive,
        lightEffect: interactive ? { color: Color.White } : null,
      };
      return new uiMaterial.ImmersiveMaterial(options);
    }
  }
  return undefined;
}

// 官方"沉浸光感生效范围外"的替代方案：backgroundEffect 玻璃效果（API 11+，不受 26 生效范围约束）
export function glassEffect(): BackgroundEffectOptions {
  const options: BackgroundEffectOptions = {
    radius: 24,
    saturation: 1.25,
    brightness: 1.08,
    color: '#20FFFFFF',
    adaptiveColor: AdaptiveColor.AVERAGE
  };
  return options;
}
