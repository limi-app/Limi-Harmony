import { HistoryDetailParams } from '../data/model/RouteParams';
import { HistoryDB } from '../utils/HistoryDB';
import { buildTitleBarOpts, getMaterialLevel } from '../components/TitleBarBuilder';
import { windowLayout } from '../utils/ResponsiveLayout';
import { formatDate, formatTime } from '../utils/DateUtils';
import { spacingText } from 'pangu_cjk';
import { BusinessError } from '@kit.BasicServicesKit';
import {
  hdsMaterial, HdsNavigation, HdsNavigationTitleMode, IconStyleMode,
} from '@kit.UIDesignKit';

@Entry
@ComponentV2
struct HistoryDetail {
  @Local originUrl: string = '';
  @Local processedUrl: string = '';
  @Local datetime: string = '';
  @Local customMaterialLevel: hdsMaterial.MaterialLevel = hdsMaterial.MaterialLevel.EXQUISITE;
  private historyId: number = -1;

  aboutToAppear(): void {
    const params = this.getUIContext().getRouter().getParams() as HistoryDetailParams;
    if (params !== null && params !== undefined) {
      this.historyId = params.historyId ?? -1;
      this.originUrl = params.originUrl ?? '';
      this.processedUrl = params.processedUrl ?? '';
      this.datetime = params.datetime ?? '';
    }
    this.customMaterialLevel = getMaterialLevel();
  }

  build() {
    HdsNavigation() {
      List({ space: 12 }) {
        ListItem() {
          Column({ space: 14 }) {
            Column({ space: 6 }) {
              Text($r('app.string.processing_results'))
                .fontSize(13)
                .fontColor($r('sys.color.font_secondary'))
                .fontWeight(FontWeight.Medium)

              Text(this.processedUrl)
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

              Text(this.originUrl)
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

              Text(spacingText(formatDate(this.datetime) + ' ' + formatTime(this.datetime)))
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
      .padding({
        left: windowLayout.horizontalMargin,
        right: windowLayout.horizontalMargin,
        bottom: 24,
      })
      .clip(false)
      .edgeEffect(EdgeEffect.Spring)
    }
    .backgroundColor($r('sys.color.background_secondary'))
    .titleMode(HdsNavigationTitleMode.MINI)
    .mode(NavigationMode.Stack)
    .titleBar(buildTitleBarOpts($r('app.string.history_detail'), this.customMaterialLevel, {
      backIcon: {
        action: (): void => {
          this.getUIContext().getRouter().back();
        }
      },
      menu: {
        value: [{
          content: {
            label: $r('app.string.delete'),
            icon: $r('sys.symbol.trash'),
            type: IconStyleMode.NORMAL,
            isEnabled: true,
            componentId: 'delete',
            action: () => {
              this.showDeleteConfirmDialog();
            }
          }
        }]
      }
    }))
    .hideTitleBar(false)
  }

  async deleteHistory(): Promise<void> {
    if (this.historyId >= 0) {
      await HistoryDB.deleteById(this.historyId);
      this.getUIContext().getRouter().back();
    }
  }

  showDeleteConfirmDialog(): void {
    try {
      this.getUIContext()
        .getPromptAction()
        .showDialog({
          title: $r('app.string.confirm_delete_title'),
          message: $r('app.string.confirm_delete_message'),
          buttons: [{ text: $r('app.string.cancel'), color: $r('sys.color.brand') },
            { text: $r('app.string.confirm'), color: $r('sys.color.warning') }]
        })
        .then((result) => {
          if (result.index === 1) {
            this.deleteHistory();
          }
        })
        .catch((err: BusinessError) => {
          console.info(`showDialog failed: ${err.code} ${err.message}`);
        });
    } catch (e) {
      console.info(`showDialog failed: ${e}`);
    }
  }
}
