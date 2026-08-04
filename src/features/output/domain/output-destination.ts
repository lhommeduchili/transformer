export type OutputDestination =
  | {
      readonly type: 'directory';
      readonly name: string;
    }
  | {
      readonly type: 'download_fallback';
      readonly name: 'Browser downloads';
    };

export type OutputDestinationSelection = {
  readonly destination: OutputDestination;
};

export type OutputDestinationAvailability =
  | { readonly status: 'available' }
  | {
      readonly status: 'unavailable';
      readonly reason: 'not_selected' | 'not_found' | 'permission_denied' | 'unknown';
    };

export type OutputWriteResult = {
  readonly outputName: string;
  readonly destination: OutputDestination;
};

export type OutputFile = {
  readonly name: string;
  readonly data: Uint8Array;
  readonly mimeType: string;
};
