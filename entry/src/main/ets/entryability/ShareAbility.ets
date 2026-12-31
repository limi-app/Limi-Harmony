import { ShareExtensionAbility, UIExtensionContentSession, Want } from '@kit.AbilityKit';
import { systemShare } from '@kit.ShareKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { PreferencesHelper } from '../utils/PreferencesHelper';
import { HistoryDB } from '../utils/HistoryDB';
import { detectBarcode, scanBarcode, scanCore } from '@kit.ScanKit';
import { uniformTypeDescriptor as utd } from '@kit.ArkData';
import { hilog } from '@kit.PerformanceAnalysisKit';

const TAG: string = 'ShareAbility';

function isWebUrl(value: string): boolean {
  const lower = value.trim().toLowerCase();
  return lower.startsWith('http://') || lower.startsWith('https://');
}

function combineContentAndUri(content: string, uri: string): string {
  const cleanContent = content.trim();
  const cleanUri = uri.trim();
  if (cleanUri.length === 0) {
    return cleanContent;
  }
  if (cleanContent.length === 0) {
    return cleanUri;
  }
  if (cleanContent.indexOf(cleanUri) >= 0) {
    return cleanContent;
  }
  if (isWebUrl(cleanUri)) {
    return `${cleanContent} ${cleanUri}`;
  }
  return cleanContent;
}

export default class ShareAbility extends ShareExtensionAbility {
  private historyInitPromise: Promise<void> = Promise.resolve();

  onCreate(): void {
    PreferencesHelper.init(this.context);
    this.historyInitPromise = HistoryDB.init(this.context).catch((err: BusinessError) => {
      hilog.error(0x0000, TAG, `HistoryDB.init failed: ${err.code} ${err.message}`);
    });
  }

  onSessionCreate(want: Want, session: UIExtensionContentSession): void {
    systemShare.getSharedData(want)
      .then(async (data: systemShare.SharedData) => {
        await this.historyInitPromise;
        const records = data.getRecords();
        let sharedText = '';
        let imageUri = '';

        if (records.length > 0) {
          const record = records[0];
          const content = record.content ?? '';
          const recordUri = record.uri ?? '';
          if (record.utd !== undefined) {
            try {
              const descriptor = utd.getTypeDescriptor(record.utd);
              if (descriptor !== null && descriptor.belongsTo(utd.UniformDataType.IMAGE)) {
                imageUri = recordUri;
              } else {
                sharedText = combineContentAndUri(content, recordUri);
              }
            } catch (e) {
              const err = e as BusinessError;
              hilog.error(0x0000, TAG, `getTypeDescriptor failed: ${err.code} ${err.message}`);
              sharedText = combineContentAndUri(content, recordUri);
            }
          } else {
            sharedText = combineContentAndUri(content, recordUri);
          }
        }

        if (imageUri.length === 0 && sharedText.length === 0 &&
          want.uri !== undefined && want.uri !== null && want.uri.length > 0) {
          if (isWebUrl(want.uri)) {
            sharedText = want.uri;
          } else {
            imageUri = want.uri;
          }
        }

        let noQrFound = false;
        if (imageUri.length > 0) {
          sharedText = await this.decodeImageBarcode(imageUri);
          if (sharedText.length === 0) {
            noQrFound = true;
          }
        }

        this.loadSharePanel(session, sharedText, noQrFound);
      })
      .catch(async (_error: BusinessError) => {
        await this.historyInitPromise;
        const sharedText = this.extractTextFromWant(want);
        this.loadSharePanel(session, sharedText, false);
      });
  }

  onSessionDestroy(_session: UIExtensionContentSession): void {
    AppStorage.setOrCreate('shareText', '');
    AppStorage.setOrCreate('shareNoQrFound', false);
    AppStorage.setOrCreate('session', null);
  }

  onDestroy(): void {
  }

  private async decodeImageBarcode(imageUri: string): Promise<string> {
    if (canIUse('SystemCapability.Multimedia.Scan.ScanBarcode')) {
      try {
        const options: scanBarcode.ScanOptions = {
          scanTypes: [scanCore.ScanType.QR_CODE],
          enableMultiMode: true,
          enableAlbum: true,
        };
        const inputImage: detectBarcode.InputImage = { uri: imageUri };
        const results = await detectBarcode.decode(inputImage, options);
        if (results.length > 0) {
          return results[0].originalValue;
        }
      } catch (e) {
        const err = e as BusinessError;
        hilog.error(0x0000, TAG, `decodeImageBarcode failed: ${err.code} ${err.message}`);
      }
    }
    return '';
  }

  private loadSharePanel(session: UIExtensionContentSession, shareText: string, noQrFound: boolean): void {
    const storage = new LocalStorage();
    storage.setOrCreate('shareText', shareText);
    storage.setOrCreate('shareNoQrFound', noQrFound);
    storage.setOrCreate('session', session);
    AppStorage.setOrCreate('shareText', shareText);
    AppStorage.setOrCreate('shareNoQrFound', noQrFound);
    AppStorage.setOrCreate('session', session);
    try {
      session.loadContent('pages/SharePanel', storage);
    } catch (e) {
      const err = e as BusinessError;
      hilog.error(0x0000, TAG, `loadContent failed: ${err.code} ${err.message}`);
    }
  }

  private extractTextFromWant(want: Want): string {
    if (want.parameters !== undefined && want.parameters !== null) {
      const params = want.parameters as Record<string, string>;
      const text = params['text'] ?? params['android.intent.extra.TEXT'] ?? '';
      if (text.length > 0) {
        return text;
      }
    }
    if (want.uri !== undefined && want.uri !== null) {
      return want.uri;
    }
    return '';
  }
}
