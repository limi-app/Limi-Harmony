export const nativeVersion: () => number;
export const nativeCreateEngine: () => number;
export const nativeCreateEngineFromBundle: (bundleJson: string) => number;
export const nativeDestroyEngine: (handle: number) => void;
export const nativeUpdateSources: (handle: number, inputsJson: string) => boolean;
export const nativeCleanUrlSync: (
  handle: number,
  url: string,
  activeMask: number,
  overridesJson: string,
  conflictPolicy: number,
  collectTrace: boolean,
) => string;
export const nativeCleanUrlWithNetwork: (
  handle: number,
  url: string,
  activeMask: number,
  overridesJson: string,
  conflictPolicy: number,
  collectTrace: boolean,
  fetchRedirect?: (url: string) => Promise<string | null>,
  fetchBody?: (url: string) => Promise<string | null>,
) => Promise<string>;
export const nativeListGroups: (handle: number, sourceId: string) => string;
export const nativeExportBundle: (handle: number) => string;
export const nativeCompileSource: (sourceId: string, rawPayload: string) => string;
export const nativeLinkModules: (modulesJson: string) => string;
