import { SymbolGlyphModifier } from '@kit.ArkUI';
import { BusinessError } from '@kit.BasicServicesKit';
import { unifiedDataChannel as udc, uniformTypeDescriptor as utd } from '@kit.ArkData';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { spacingText } from 'pangu_cjk';
import { LimiHistory } from '../data/model/LimiHistory';
import { IrSourceId } from '../ir/LimiIrModel';
import { RulePage } from '../pages/RulePage';
import { SettingPage } from '../pages/SettingPage';
import {
  ListGroupSection,
  NavigationItem,
  PreferenceGroup,
  PreferenceItem,
} from '../components/PreferenceGroup';
import { copyToClipboard } from '../utils/ClipboardUtil';
import { formatDate, formatTime } from '../utils/DateUtils';
import { DESKTOP_TITLE_BAR_HEIGHT_VP, windowLayout } from '../utils/ResponsiveLayout';
import { DesktopRuleGroupController, DesktopRuleGroupPane } from './DesktopRuleGroupPane';

interface DesktopNavItem {
  index: number;
  icon: Resource;
  selectedIcon: Resource;
  label: Resource;
}

class DesktopHistoryGroup {
  date: string = '';
  items: LimiHistory[] = [];
}

const DESKTOP_NAV_ITEMS: DesktopNavItem[] = [
  {
    index: 0,
    icon: $r('sys.symbol.house'),
    selectedIcon: $r('sys.symbol.house_fill'),
    label: $r('app.string.home'),
  },
  {
    index: 1,
    icon: $r('sys.symbol.list_bullet_square'),
    selectedIcon: $r('sys.symbol.list_bullet_square_fill'),
    label: $r('app.string.rule'),
  },
  {
    index: 2,
    icon: $r('sys.symbol.gearshape'),
    selectedIcon: $r('sys.symbol.gearshape_fill'),
    label: $r('app.string.setting'),
  },
];

@ComponentV2
export struct DesktopShell {
  @Param historyList: LimiHistory[] = [];
  @Param anyCloudRuleEnabled: boolean = false;
  @Param isSyncing: boolean = false;
  @Param cloudVersionTime: number = 0;
  @Param braveCleanUrlsVersion: string = '';
  @Param braveDebounceVersion: string = '';
  @Param braveQueryFilterVersion: string = '';
  @Param clearUrlsVersion: string = '';
  @Param untrackerVersion: string = '';
  @Param overridesRevision: number = 0;
  @Param keyboardHeightVp: number = 0;
  @Event onOpenTextSheet: () => void = () => {
  };
  @Event onProcessDroppedText: (text: string) => void = () => {
  };
  @Event onDeleteHistory: (id: number) => void = () => {
  };
  @Event onCloudRuleEnabledChange: (id: string, value: boolean) => void = () => {
  };
  @Event onSyncRules: () => void = () => {
  };
  @Event onReloadHistory: () => void = () => {
  };
  @Event onOverridesBump: () => void = () => {
  };

  @Local currentTab: number = 0;
  @Local showSideBar: boolean = true;
  @Local hoveredNavIndex: number = -1;
  @Local selectedHistory: LimiHistory | undefined = undefined;
  @Local activeRuleGroupSource: string = '';
  private ruleGroupController: DesktopRuleGroupController = new DesktopRuleGroupController();

  private switchTab(index: number): void {
    this.currentTab = index;
    this.selectedHistory = undefined;
    this.activeRuleGroupSource = '';
    if (index === 0) {
      this.onReloadHistory();
    }
  }

  private hasSubpage(): boolean {
    return (this.currentTab === 0 && this.selectedHistory !== undefined) ||
      (this.currentTab === 1 && this.activeRuleGroupSource.length > 0);
  }

  private navigateBack(): void {
    if (this.currentTab === 0 && this.selectedHistory !== undefined) {
      this.selectedHistory = undefined;
      return;
    }
    if (this.currentTab === 1 && this.activeRuleGroupSource.length > 0) {
      this.activeRuleGroupSource = '';
      this.onOverridesBump();
    }
  }

  private getCurrentTitle(): Resource {
    if (this.currentTab === 0 && this.selectedHistory !== undefined) {
      return $r('app.string.history_detail');
    }
    if (this.currentTab === 1 && this.activeRuleGroupSource.length > 0) {
      return this.activeRuleGroupSource === IrSourceId.UNTRACKER
        ? $r('app.string.untracker_rule')
        : $r('app.string.clear_urls_rule');
    }
    return DESKTOP_NAV_ITEMS[this.currentTab].label;
  }

  private getGroupedHistory(): DesktopHistoryGroup[] {
    const groupMap: Record<string, LimiHistory[]> = {};
    const dateOrder: string[] = [];
    for (let i = 0; i < this.historyList.length; i++) {
      const item = this.historyList[i];
      const date = formatDate(item.datetime);
      if (groupMap[date] === undefined) {
        groupMap[date] = [];
        dateOrder.push(date);
      }
      groupMap[date].push(item);
    }
    const groups: DesktopHistoryGroup[] = [];
    for (let i = 0; i < dateOrder.length; i++) {
      const g = new DesktopHistoryGroup();
      g.date = dateOrder[i];
      g.items = groupMap[dateOrder[i]];
      groups.push(g);
    }
    return groups;
  }

  private getHistorySections(): ListGroupSection[] {
    const groups = this.getGroupedHistory();
    const sections: ListGroupSection[] = [];
    for (let i = 0; i < groups.length; i++) {
      sections.push(new ListGroupSection(
        spacingText(groups[i].date),
        groups[i].items,
        (item: PreferenceItem) => (item as LimiHistory).id.toString(),
      ));
    }
    return sections;
  }

  private confirmDeleteHistory(item: LimiHistory): void {
    try {
      this.getUIContext().getPromptAction().showDialog({
        title: $r('app.string.confirm_delete_title'),
        message: $r('app.string.confirm_delete_message'),
        buttons: [
          { text: $r('app.string.cancel'), color: $r('sys.color.brand') },
          { text: $r('app.string.confirm'), color: $r('sys.color.warning') },
        ],
      }).then((result) => {
        if (result.index === 1) {
          this.onDeleteHistory(item.id);
          if (this.selectedHistory !== undefined && this.selectedHistory.id === item.id) {
            this.selectedHistory = undefined;
          }
        }
      }).catch((err: BusinessError) => {
        hilog.error(0x0001, 'DesktopShell', `showDialog failed: ${err.code}`);
      });
    } catch (_e) {
    }
  }

  private extractDroppedText(event: DragEvent): string {
    try {
      const data = event.getData();
      if (data === undefined || data === null) {
        return '';
      }
      const records = data.getRecords();
      const parts: string[] = [];
      for (let i = 0; i < records.length; i++) {
        const record = records[i];
        const recType = record.getType();
        if (recType === utd.UniformDataType.PLAIN_TEXT) {
          const plain = record as udc.PlainText;
          if (plain.textContent !== undefined && plain.textContent.trim().length > 0) {
            parts.push(plain.textContent.trim());
          }
        } else if (recType === utd.UniformDataType.HYPERLINK) {
          const link = record as udc.Hyperlink;
          if (link.url !== undefined && link.url.trim().length > 0) {
            parts.push(link.url.trim());
          }
        }
      }
      return parts.join('\n');
    } catch (_e) {
      return '';
    }
  }

  @Builder
  historyContextMenu(item: LimiHistory) {
    Menu() {
      MenuItem({
        content: $r('app.string.copy'),
        symbolStartIcon: new SymbolGlyphModifier($r('sys.symbol.plus_square_on_square')),
      })
        .onClick(() => {
          copyToClipboard(this.getUIContext(), item.processedUrl);
        })
      MenuItem({
        content: $r('app.string.delete'),
        symbolStartIcon: new SymbolGlyphModifier($r('sys.symbol.trash')),
      })
        .onClick(() => {
          this.confirmDeleteHistory(item);
        })
    }
  }

  @Builder
  renderHistoryItem(item: PreferenceItem, _index: number) {
    Column() {
      NavigationItem({
        maxLines: 3,
        title: formatTime((item as LimiHistory).datetime),
        summary: (item as LimiHistory).processedUrl,
        onNavClick: () => {
          this.selectedHistory = item as LimiHistory;
        },
      })
    }
    .width('100%')
    .borderRadius(16)
    .hoverEffect(HoverEffect.Highlight)
    .bindContextMenu(this.historyContextMenu(item as LimiHistory), ResponseType.RightClick)
  }

  @Builder
  HistoryDetailPane(item: LimiHistory) {
    List({ space: 12 }) {
      ListItem() {
        Column({ space: 14 }) {
          Column({ space: 6 }) {
            Text($r('app.string.processing_results'))
              .fontSize(13)
              .fontColor($r('sys.color.font_secondary'))
              .fontWeight(FontWeight.Medium)

            Text(item.processedUrl)
              .fontSize(15)
              .fontColor($r('sys.color.font_primary'))
              .copyOption(CopyOptions.LocalDevice)
              .width('100%')
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)

          Divider()
            .strokeWidth('1px')
            .color($r('sys.color.comp_divider'))

          Column({ space: 6 }) {
            Text($r('app.string.original_text'))
              .fontSize(13)
              .fontColor($r('sys.color.font_secondary'))
              .fontWeight(FontWeight.Medium)

            Text(item.originUrl)
              .fontSize(15)
              .fontColor($r('sys.color.font_primary'))
              .copyOption(CopyOptions.LocalDevice)
              .width('100%')
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)

          Divider()
            .strokeWidth('1px')
            .color($r('sys.color.comp_divider'))

          Column({ space: 6 }) {
            Text($r('app.string.time_label'))
              .fontSize(13)
              .fontColor($r('sys.color.font_secondary'))
              .fontWeight(FontWeight.Medium)

            Text(spacingText(formatDate(item.datetime) + ' ' + formatTime(item.datetime)))
              .fontSize(15)
              .fontColor($r('sys.color.font_primary'))
              .copyOption(CopyOptions.LocalDevice)
              .width('100%')
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
        }
        .width('100%')
        .padding(16)
        .backgroundColor($r('sys.color.comp_background_list_card'))
        .borderRadius(21)
      }
      .margin({ top: 12 })
    }
    .width('100%')
    .height('100%')
    .padding({ left: 24, right: 24, bottom: 24 })
    .edgeEffect(EdgeEffect.Spring)
  }

  @Builder
  SideBarPanel() {
    Column() {
      Row({ space: 10 }) {
        Image($r('app.media.limiStart'))
          .width(24)
          .height(24)
          .borderRadius(6)
          .objectFit(ImageFit.Contain)

        Text('Limi')
          .fontSize(16)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('sys.color.font_primary'))

        Blank()

        Button({ type: ButtonType.Normal }) {
          SymbolGlyph($r('sys.symbol.open_sidebar'))
            .fontSize(18)
            .fontColor([$r('sys.color.icon_secondary')])
        }
        .id('desktop_sidebar_collapse_btn')
        .width(32)
        .height(32)
        .borderRadius(8)
        .backgroundColor(Color.Transparent)
        .hoverEffect(HoverEffect.Highlight)
        .onClick(() => {
          this.showSideBar = false;
        })
      }
      .width('100%')
      .height(DESKTOP_TITLE_BAR_HEIGHT_VP)
      .padding({ left: 16, right: 12 })
      .alignItems(VerticalAlign.Center)

      Column({ space: 4 }) {
        ForEach(DESKTOP_NAV_ITEMS, (item: DesktopNavItem) => {
          Row({ space: 12 }) {
            SymbolGlyph(this.currentTab === item.index ? item.selectedIcon : item.icon)
              .fontSize(20)
              .fontColor([this.currentTab === item.index
                ? $r('sys.color.brand')
                : $r('sys.color.icon_primary')])

            Text(item.label)
              .fontSize(15)
              .fontWeight(this.currentTab === item.index ? FontWeight.Medium : FontWeight.Regular)
              .fontColor(this.currentTab === item.index
                ? $r('sys.color.brand')
                : $r('sys.color.font_primary'))
              .layoutWeight(1)
          }
          .id(`desktop_nav_${item.index}`)
          .width('100%')
          .height(44)
          .padding({ left: 12, right: 12 })
          .borderRadius(12)
          .alignItems(VerticalAlign.Center)
          .backgroundColor(this.currentTab === item.index
            ? '#1A0A59F7'
            : (this.hoveredNavIndex === item.index ? $r('sys.color.interactive_hover') : Color.Transparent))
          .onHover((isHover: boolean) => {
            this.hoveredNavIndex = isHover
              ? item.index
              : (this.hoveredNavIndex === item.index ? -1 : this.hoveredNavIndex);
          })
          .onClick(() => {
            this.switchTab(item.index);
          })
        }, (item: DesktopNavItem) => `${item.index}`)
      }
      .width('100%')
      .padding({ left: 12, right: 12, top: 8 })
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Color.Transparent)
    .backgroundBlurStyle(BlurStyle.BACKGROUND_THICK, {
      colorMode: ThemeColorMode.SYSTEM,
      adaptiveColor: AdaptiveColor.DEFAULT,
      policy: BlurStyleActivePolicy.FOLLOWS_WINDOW_ACTIVE_STATE,
      inactiveColor: $r('sys.color.background_primary'),
    })
  }

  @Builder
  ContentTopBar() {
    Row({ space: 10 }) {
      if (!this.showSideBar) {
        Button({ type: ButtonType.Normal }) {
          SymbolGlyph($r('sys.symbol.open_sidebar'))
            .fontSize(18)
            .fontColor([$r('sys.color.icon_primary')])
        }
        .id('desktop_sidebar_expand_btn')
        .width(36)
        .height(36)
        .borderRadius(18)
        .backgroundColor($r('sys.color.comp_background_tertiary'))
        .hoverEffect(HoverEffect.Highlight)
        .onClick(() => {
          this.showSideBar = true;
        })
      }

      if (this.hasSubpage()) {
        Button({ type: ButtonType.Circle }) {
          SymbolGlyph($r('sys.symbol.chevron_left'))
            .fontSize(20)
            .fontColor([$r('sys.color.icon_primary')])
        }
        .id('desktop_back_btn')
        .width(36)
        .height(36)
        .backgroundColor($r('sys.color.comp_background_tertiary'))
        .hoverEffect(HoverEffect.Highlight)
        .onClick(() => {
          this.navigateBack();
        })
      }

      Text(this.getCurrentTitle())
        .fontSize(20)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('sys.color.font_primary'))

      Blank()

      if (this.currentTab === 0 && this.selectedHistory === undefined) {
        Button({ type: ButtonType.Circle }) {
          SymbolGlyph($r('sys.symbol.plus'))
            .fontSize(20)
            .fontColor([$r('sys.color.icon_primary')])
        }
        .id('desktop_add_btn')
        .width(36)
        .height(36)
        .backgroundColor($r('sys.color.comp_background_tertiary'))
        .hoverEffect(HoverEffect.Highlight)
        .onClick(() => {
          this.onOpenTextSheet();
        })
      } else if (this.currentTab === 0 && this.selectedHistory !== undefined) {
        Button({ type: ButtonType.Circle }) {
          SymbolGlyph($r('sys.symbol.trash'))
            .fontSize(18)
            .fontColor([$r('sys.color.icon_primary')])
        }
        .id('desktop_delete_history_btn')
        .width(36)
        .height(36)
        .backgroundColor($r('sys.color.comp_background_tertiary'))
        .hoverEffect(HoverEffect.Highlight)
        .onClick(() => {
          if (this.selectedHistory !== undefined) {
            this.confirmDeleteHistory(this.selectedHistory);
          }
        })
      } else if (this.currentTab === 1 && this.activeRuleGroupSource.length === 0 && this.anyCloudRuleEnabled) {
        Button({ type: ButtonType.Circle }) {
          if (this.isSyncing) {
            LoadingProgress()
              .width(20)
              .height(20)
              .color($r('sys.color.icon_primary'))
          } else {
            SymbolGlyph($r('sys.symbol.arrow_2_circlepath'))
              .fontSize(18)
              .fontColor([$r('sys.color.icon_primary')])
          }
        }
        .id('desktop_sync_rules_btn')
        .width(36)
        .height(36)
        .backgroundColor($r('sys.color.comp_background_tertiary'))
        .enabled(!this.isSyncing)
        .hoverEffect(HoverEffect.Highlight)
        .onClick(() => {
          this.onSyncRules();
        })
      } else if (this.currentTab === 1 && this.activeRuleGroupSource.length > 0) {
        Button({ type: ButtonType.Circle }) {
          SymbolGlyph($r('sys.symbol.dot_grid_2x2'))
            .fontSize(18)
            .fontColor([$r('sys.color.icon_primary')])
        }
        .id('desktop_rule_group_more_btn')
        .width(36)
        .height(36)
        .backgroundColor($r('sys.color.comp_background_tertiary'))
        .hoverEffect(HoverEffect.Highlight)
        .bindMenu([
          {
            value: $r('app.string.rule_groups_enable_all'),
            symbolIcon: new SymbolGlyphModifier($r('sys.symbol.checkmark_circle')),
            action: () => {
              this.ruleGroupController.onEnableAll();
            }
          },
          {
            value: $r('app.string.rule_groups_disable_all'),
            symbolIcon: new SymbolGlyphModifier($r('sys.symbol.xmark_circle')),
            action: () => {
              this.ruleGroupController.onDisableAll();
            }
          },
          {
            value: $r('app.string.rule_groups_reset_default'),
            symbolIcon: new SymbolGlyphModifier($r('sys.symbol.arrow_counterclockwise')),
            action: () => {
              this.ruleGroupController.onResetDefault();
            }
          },
        ])
      }
    }
    .width('100%')
    .height(DESKTOP_TITLE_BAR_HEIGHT_VP)
    .padding({
      left: 24,
      right: windowLayout.titleButtonAvoidRightVp,
    })
    .alignItems(VerticalAlign.Center)
  }

  @Builder
  MainContentPanel() {
    Column() {
      this.ContentTopBar()

      Column() {
        if (this.currentTab === 0) {
          if (this.selectedHistory !== undefined) {
            this.HistoryDetailPane(this.selectedHistory)
          } else if (this.historyList.length === 0) {
            Column() {
              Text($r('app.string.no_history'))
                .fontSize(14)
                .fontColor($r('sys.color.font_tertiary'))
            }
            .width('100%')
            .height('100%')
            .justifyContent(FlexAlign.Center)
            .alignItems(HorizontalAlign.Center)
          } else {
            PreferenceGroup({
              sections: this.getHistorySections(),
              itemContent: (item: PreferenceItem, index: number) => {
                this.renderHistoryItem(item, index);
              },
            })
          }
        } else if (this.currentTab === 1) {
          if (this.activeRuleGroupSource.length > 0) {
            DesktopRuleGroupPane({
              sourceId: this.activeRuleGroupSource,
              controller: this.ruleGroupController,
              onOverridesChanged: () => {
                this.onOverridesBump();
              },
            })
          } else {
            RulePage({
              cloudVersionTime: this.cloudVersionTime,
              braveCleanUrlsVersion: this.braveCleanUrlsVersion,
              braveDebounceVersion: this.braveDebounceVersion,
              braveQueryFilterVersion: this.braveQueryFilterVersion,
              clearUrlsVersion: this.clearUrlsVersion,
              untrackerVersion: this.untrackerVersion,
              overridesRevision: this.overridesRevision,
              onCloudRuleEnabledChange: (id: string, value: boolean) => {
                this.onCloudRuleEnabledChange(id, value);
              },
              onOpenRuleGroups: (sourceId: string) => {
                this.activeRuleGroupSource = sourceId;
              },
            })
          }
        } else {
          SettingPage({
            keyboardHeightVp: this.keyboardHeightVp,
          })
        }
      }
      .width('100%')
      .layoutWeight(1)
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('sys.color.background_secondary'))
  }

  build() {
    Stack() {
      SideBarContainer(SideBarContainerType.Embed) {
        this.SideBarPanel()
        this.MainContentPanel()
      }
      .showSideBar(this.showSideBar)
      .showControlButton(false)
      .sideBarWidth(220)
      .minSideBarWidth(192)
      .maxSideBarWidth(260)
      .minContentWidth(460)
      .autoHide(true)
      .divider({
        strokeWidth: '1px',
        color: $r('sys.color.comp_divider'),
      })
      .onChange((isShowing: boolean) => {
        this.showSideBar = isShowing;
      })
      .width('100%')
      .height('100%')
    }
    .width('100%')
    .height('100%')
    .allowDrop([utd.UniformDataType.PLAIN_TEXT, utd.UniformDataType.HYPERLINK])
    .onDrop((event: DragEvent) => {
      const dropped = this.extractDroppedText(event);
      if (dropped.length > 0) {
        this.onProcessDroppedText(dropped);
      }
    })
    .keyboardShortcut('1', [ModifierKey.CTRL], () => {
      this.switchTab(0);
    })
    .keyboardShortcut('2', [ModifierKey.CTRL], () => {
      this.switchTab(1);
    })
    .keyboardShortcut('3', [ModifierKey.CTRL], () => {
      this.switchTab(2);
    })
    .keyboardShortcut('n', [ModifierKey.CTRL], () => {
      this.onOpenTextSheet();
    })
    .keyboardShortcut('b', [ModifierKey.CTRL], () => {
      this.showSideBar = !this.showSideBar;
    })
    .keyboardShortcut('r', [ModifierKey.CTRL], () => {
      if (this.anyCloudRuleEnabled && !this.isSyncing) {
        this.onSyncRules();
      }
    })
    .keyboardShortcut(FunctionKey.ESC, [], () => {
      if (this.hasSubpage()) {
        this.navigateBack();
      }
    })
  }
}
