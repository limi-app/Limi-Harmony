import { deviceInfo } from '@kit.BasicServicesKit';
import { uiMaterial } from '@kit.ArkUI';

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
