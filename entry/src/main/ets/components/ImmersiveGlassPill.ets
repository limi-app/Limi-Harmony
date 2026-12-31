import {
  buildPointLightGradient,
  createLightFadeInAnimation,
  createLightFadeOutAnimation,
  createPressHaloShadow,
  createPressPointLightEffect,
  glassEffect,
} from './ImmersiveLight';

@ComponentV2
export struct ImmersiveGlassPill {
  @Param fullWidth: boolean = false;
  @Param pillPadding: Length | Padding = 12;
  @Param pillRadius: number = 20;
  @Param bottomMargin: number = 0;
  @Event onPillClick: () => void = () => {
  };
  @BuilderParam content: () => void = this.emptyContent;
  @Local isPressed: boolean = false;
  @Local lightOpacity: number = 0;
  @Local lightX: number = 0;
  @Local lightY: number = 20;
  @Local surfaceWidth: number = 0;
  @Local surfaceHeight: number = 0;

  @Builder
  emptyContent(): void {
  }

  private handleTouch(event: TouchEvent): void {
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
    Stack({ alignContent: Alignment.Start }) {
      if (this.surfaceWidth > 0 && this.surfaceHeight > 0) {
        Column()
          .width(this.surfaceWidth)
          .height(this.surfaceHeight)
          .borderRadius(this.pillRadius)
          .backgroundColor('#0E000000')
          .radialGradient(buildPointLightGradient(
            this.lightX,
            this.lightY,
            this.surfaceWidth,
            false
          ))
          .border({
            width: 1,
            color: '#E6FFFFFF',
          })
          .opacity(this.lightOpacity)
          .hitTestBehavior(HitTestMode.None)
      }

      Row() {
        this.content()
      }
      .width(this.fullWidth ? '100%' : undefined)
      .padding(this.pillPadding)
    }
    .width(this.fullWidth ? '100%' : undefined)
    .backgroundColor($r('sys.color.comp_background_tertiary'))
    .backgroundEffect(glassEffect())
    .borderRadius(this.pillRadius)
    .clip(true)
    .margin({ bottom: this.bottomMargin })
    .clickEffect({ level: ClickEffectLevel.MIDDLE, scale: 0.97 })
    .visualEffect(createPressPointLightEffect(this.isPressed, false))
    .shadow(createPressHaloShadow(this.isPressed, false))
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
      this.onPillClick();
    })
  }
}
