import { HdsListItemCard, SuffixArrow, SuffixCustomBuilder, SuffixTextAndArrow } from '@kit.UIDesignKit';
import { TextModifier } from '@kit.ArkUI';
import { deviceInfo } from '@kit.BasicServicesKit';
import { createToggleMaterial } from './ImmersiveLight';

/**
 * 标记接口：所有可被 PreferenceGroup 渲染的列表项类型应实现此接口。
 */
export interface PreferenceItem {
}

export class ListGroupSection {
  title: string | Resource = '';
  items: PreferenceItem[] = [];
  keyGenerator: ((item: PreferenceItem) => string) | null = null;

  constructor(title: string | Resource = '', items: PreferenceItem[] = [],
    keyGenerator: ((item: PreferenceItem) => string) | null = null) {
    this.title = title;
    this.items = items;
    this.keyGenerator = keyGenerator;
  }
}

@ComponentV2
export struct PreferenceGroup {
  @Param sections: ListGroupSection[] = [];
  @Param space: number = 12;
  @Param cardRadius: number = 21;
  @Param scroller?: Scroller = undefined;
  @BuilderParam itemContent: (item: PreferenceItem, index: number) => void = this.defaultItemContent;

  @Builder
  defaultItemContent(item: PreferenceItem, index: number) {
  }

  hasTitle(section: ListGroupSection): boolean {
    if (typeof section.title === 'string') {
      return section.title.length > 0;
    }
    return true;
  }

  build() {
    List({ space: this.space, scroller: this.scroller }) {
      ForEach(this.sections, (section: ListGroupSection, sectionIndex: number) => {
        if (this.hasTitle(section)) {
          ListItem() {
            Text(section.title)
              .fontSize(14)
              .fontColor($r('sys.color.font_secondary'))
              .fontWeight(FontWeight.Medium)
              .margin({ top: 12, left: 14 })
          }
        }
        ListItem() {
          Column() {
            ForEach(section.items, (item: PreferenceItem, itemIndex: number) => {
              Column() {
                this.itemContent(item, itemIndex)
              }.width('100%')

              if (itemIndex < section.items.length - 1) {
                Divider()
                  .strokeWidth('1px')
                  .color($r('sys.color.comp_divider'))
                  .margin({ left: 12, right: 12 })
              }
            }, (item: PreferenceItem, itemIndex: number) => {
              if (section.keyGenerator !== null) {
                return section.keyGenerator(item);
              }
              return `${sectionIndex}_${itemIndex}`;
            })
          }
          .width('100%')
          .backgroundColor($r('sys.color.comp_background_list_card'))
          .borderRadius(this.cardRadius)
          .padding(6)
          .clip(true)
        }
      }, (section: ListGroupSection, sectionIndex: number) => `${sectionIndex}_${section.items.length}`)
    }
    .width('100%')
    .height('100%')
    .padding({
      left: 16,
      right: 16
    })
    .clip(false)
    .cachedCount(4, true)
    .edgeEffect(EdgeEffect.Spring)
  }
}

@ComponentV2
export struct SwitchItem {
  @Param title: string | Resource = '';
  @Param summary: string | Resource = '';
  @Param maxLines: number = 0;
  @Param checked: boolean = false;
  @Param isEnabled: boolean = true;
  @Param clickable: boolean = false;
  @Event onChange: (value: boolean) => void = () => {
  };
  @Event onItemClick: () => void = () => {
  };

  hasSummary(): boolean {
    if (typeof this.summary === 'string') {
      return this.summary.length > 0;
    }
    return true;
  }

  handleToggle(isOn: boolean): void {
    if (!this.isEnabled) {
      return;
    }
    if (isOn !== this.checked) {
      this.onChange(isOn);
    }
  }

  buildDescriptionModifier(): TextModifier | undefined {
    const color = this.isEnabled ? $r('sys.color.font_secondary') : $r('sys.color.font_tertiary');
    const mod = new TextModifier().fontColor(color);
    if (this.maxLines > 0) {
      mod.maxLines(this.maxLines).textOverflow({ overflow: TextOverflow.Ellipsis });
    }
    return mod;
  }

  @Builder
  toggleSuffix() {
    Row({ space: 10 }) {
      if (this.clickable) {
        SymbolGlyph($r('sys.symbol.chevron_right'))
          .fontSize(16)
          .fontColor([$r('sys.color.icon_secondary')])
      }
      if (deviceInfo.apiAvailable('26.0.0')) {
        Toggle({ type: ToggleType.Switch, isOn: this.checked })
          .enabled(this.isEnabled)
          .onChange((isOn: boolean) => {
            this.handleToggle(isOn);
          })
          .systemMaterial(createToggleMaterial())
      } else {
        Toggle({ type: ToggleType.Switch, isOn: this.checked })
          .enabled(this.isEnabled)
          .onChange((isOn: boolean) => {
            this.handleToggle(isOn);
          })
      }
    }
    .alignItems(VerticalAlign.Center)
    .margin({ right: this.clickable ? 4 : 0 })
  }

  build() {
    HdsListItemCard({
      textItem: {
        primaryText: {
          text: this.title,
          modifier: this.isEnabled ? undefined : new TextModifier().fontColor($r('sys.color.font_tertiary'))
        },
        description: this.hasSummary() ? {
          text: this.summary,
          modifier: this.buildDescriptionModifier()
        } : undefined
      },
      suffixItem: new SuffixCustomBuilder((): void => {
        this.toggleSuffix()
      }),
      cardPrefixMargin: 0,
      cardSuffixMargin: 0,
      cardBackgroundColor: Color.Transparent,
      onClick: this.clickable ? () => {
        this.onItemClick();
      } : undefined
    })
  }
}

@ComponentV2
export struct NavigationItem {
  @Param title: string | Resource = '';
  @Param summary: string | Resource = '';
  @Param valueText: string | Resource = '';
  @Param maxLines: number = 0;
  @Param showArrow: boolean = true;
  @Event onNavClick: () => void = () => {
  };

  hasSummary(): boolean {
    if (typeof this.summary === 'string') {
      return this.summary.length > 0;
    }
    return true;
  }

  hasValueText(): boolean {
    if (typeof this.valueText === 'string') {
      return this.valueText.length > 0;
    }
    return true;
  }

  buildSuffixItem(): SuffixTextAndArrow | SuffixArrow | undefined {
    if (this.hasValueText() && this.showArrow) {
      return new SuffixTextAndArrow(
        {
          text: this.valueText,
          modifier: new TextModifier().fontColor($r('sys.color.font_secondary'))
        },
        { color: $r('sys.color.icon_secondary') }
      );
    }
    if (this.showArrow) {
      return new SuffixArrow({ color: $r('sys.color.icon_secondary') });
    }
    return undefined;
  }

  build() {
    HdsListItemCard({
      textItem: {
        primaryText: {
          text: this.title
        },
        description: this.hasSummary() ? {
          text: this.summary,
          modifier: this.maxLines > 0
            ? new TextModifier()
              .fontColor($r('sys.color.font_secondary'))
              .maxLines(this.maxLines)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
            : new TextModifier().fontColor($r('sys.color.font_secondary'))
        } : undefined
      },
      suffixItem: this.buildSuffixItem(),
      cardPrefixMargin: 0,
      cardSuffixMargin: 0,
      cardBackgroundColor: Color.Transparent,
      onClick: () => {
        this.onNavClick();
      }
    })
  }
}
