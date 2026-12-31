import {
  buildPointLightGradient,
  createLightFadeInAnimation,
  createLightFadeOutAnimation,
  createPressHaloShadow,
  createPressPointLightEffect,
  glassEffect,
} from './ImmersiveLight';

@ComponentV2
export struct ActionButton {
  @Param icon: Resource = $r('sys.symbol.checkmark');
  @Param label: string | Resource = '';
  @Param isEnabled: boolean = true;
  @Param styleMode: ButtonStyleMode = ButtonStyleMode.NORMAL;
  @Event onButtonClick: () => void = () => {
  };
  @Local isPressed: boolean = false;
  @Local lightOpacity: number = 0;
  @Local lightX: number = 0;
  @Local lightY: number = 20;
  @Local surfaceWidth: number = 160;
  @Local surfaceHeight: number = 40;

  private isEmphasized(): boolean {
    return this.styleMode === ButtonStyleMode.EMPHASIZED;
  }

  private buttonGlass(): BackgroundEffectOptions | undefined {
    return this.styleMode === ButtonStyleMode.NORMAL ? glassEffect() : undefined;
  }

  private handleTouch(event: TouchEvent): void {
    if (!this.isEnabled) {
      return;
    }
    const touches = event.touches;
    if (event.type === TouchType.Down) {
      if (touches.length > 0) {
        this.lightX = touches[0].x;
        this.lightY = touches[0].y;
      } else {
        this.lightX = this.surfaceWidth / 2;
        this.lightY = this.surfaceHeight / 2;
      }
      this.isPressed = true;
      this.getUIContext().animateTo(createLightFadeInAnimation(), () => {
        this.lightOpacity = 1;
      });
    } else if (event.type === TouchType.Move) {
      if (touches.length > 0) {
        const tx = touches[0].x;
        const ty = touches[0].y;
        const inside = tx >= -12 && tx <= this.surfaceWidth + 12 &&
          ty >= -12 && ty <= this.surfaceHeight + 12;
        if (inside) {
          this.lightX = tx;
          this.lightY = ty;
          if (!this.isPressed) {
            this.isPressed = true;
            this.getUIContext().animateTo(createLightFadeInAnimation(), () => {
              this.lightOpacity = 1;
            });
          }
        } else if (this.isPressed) {
          this.releasePress();
        }
      }
    } else if (event.type === TouchType.Up || event.type === TouchType.Cancel) {
      this.releasePress();
    }
  }

  private releasePress(): void {
    this.isPressed = false;
    this.getUIContext().animateTo(createLightFadeOutAnimation(), () => {
      this.lightOpacity = 0;
    });
  }

  build() {
    if (this.isEnabled) {
      Button() {
        Stack({ alignContent: Alignment.Center }) {
          Column()
            .width('100%')
            .height('100%')
            .borderRadius(20)
            .backgroundColor(this.isEmphasized() ? Color.Transparent : '#0E000000')
            .radialGradient(buildPointLightGradient(
              this.lightX,
              this.lightY,
              this.surfaceWidth,
              this.isEmphasized()
            ))
            .border({
              width: 1,
              color: this.isEmphasized() ? '#88FFFFFF' : '#E6FFFFFF',
            })
            .opacity(this.lightOpacity)
            .hitTestBehavior(HitTestMode.None)

          Row({ space: 6 }) {
            SymbolGlyph(this.icon)
              .fontSize(18)
              .fontColor([this.isEmphasized()
                ? $r('sys.color.font_on_primary')
                : $r('sys.color.icon_primary')])
            Text(this.label)
              .fontSize(14)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.isEmphasized()
                ? $r('sys.color.font_on_primary')
                : $r('sys.color.font_primary'))
          }
        }
        .width('100%')
        .height('100%')
        .borderRadius(20)
        .clip(true)
      }
      .layoutWeight(1)
      .height(40)
      .padding(0)
      .buttonStyle(this.styleMode)
      .backgroundEffect(this.buttonGlass())
      .stateEffect(false)
      .clickEffect({ level: ClickEffectLevel.MIDDLE, scale: 0.95 })
      .visualEffect(createPressPointLightEffect(this.isPressed, this.isEmphasized()))
      .shadow(createPressHaloShadow(this.isPressed, this.isEmphasized()))
      .onAreaChange((_old: Area, newArea: Area) => {
        const w = Number(newArea.width);
        const h = Number(newArea.height);
        if (w > 0) {
          this.surfaceWidth = w;
        }
        if (h > 0) {
          this.surfaceHeight = h;
        }
      })
      .onTouch((event: TouchEvent) => {
        this.handleTouch(event);
      })
      .onClick(() => {
        this.onButtonClick();
      })
    } else {
      Button() {
        Row({ space: 6 }) {
          SymbolGlyph(this.icon)
            .fontSize(18)
            .fontColor([this.isEmphasized()
              ? $r('sys.color.font_on_primary')
              : $r('sys.color.icon_primary')])
            .opacity(0.4)
          Text(this.label)
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.isEmphasized()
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
