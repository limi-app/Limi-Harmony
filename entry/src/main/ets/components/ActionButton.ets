import { glassEffect } from './ImmersiveLight';

@ComponentV2
export struct ActionButton {
  @Param icon: Resource = $r('sys.symbol.checkmark');
  @Param label: string | Resource = '';
  @Param isEnabled: boolean = true;
  @Param styleMode: ButtonStyleMode = ButtonStyleMode.NORMAL;
  @Event onButtonClick: () => void = () => {
  };

  buttonGlass(): BackgroundEffectOptions | undefined {
    return this.styleMode === ButtonStyleMode.NORMAL ? glassEffect() : undefined;
  }

  build() {
    if (this.isEnabled) {
      Button() {
        Row({ space: 6 }) {
          SymbolGlyph(this.icon)
            .fontSize(18)
            .fontColor([this.styleMode === ButtonStyleMode.EMPHASIZED
              ? $r('sys.color.font_on_primary')
              : $r('sys.color.icon_primary')])
          Text(this.label)
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.styleMode === ButtonStyleMode.EMPHASIZED
              ? $r('sys.color.font_on_primary')
              : $r('sys.color.font_primary'))
        }
      }
      .layoutWeight(1)
      .height(40)
      .buttonStyle(this.styleMode)
      .backgroundEffect(this.buttonGlass())
      .onClick(() => {
        this.onButtonClick();
      })
    } else {
      Button() {
        Row({ space: 6 }) {
          SymbolGlyph(this.icon)
            .fontSize(18)
            .fontColor([this.styleMode === ButtonStyleMode.EMPHASIZED
              ? $r('sys.color.font_on_primary')
              : $r('sys.color.icon_primary')])
            .opacity(0.4)
          Text(this.label)
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.styleMode === ButtonStyleMode.EMPHASIZED
              ? $r('sys.color.font_on_primary')
              : $r('sys.color.font_primary'))
            .opacity(0.4)
        }
      }
      .layoutWeight(1)
      .height(40)
      .buttonStyle(this.styleMode)
      .backgroundEffect(this.buttonGlass())
      .stateEffect(false)
      .enabled(false)
    }
  }
}
