import type {
  OutputDestinationAvailability,
  OutputDestination,
  OutputDestinationSelection,
  OutputFile,
  OutputWriteResult,
} from './output-destination';

export type OutputWriterPort = {
  readonly destination: OutputDestination;
  readonly checkDestination: () => Promise<OutputDestinationAvailability>;
  readonly chooseDestination: () => Promise<OutputDestinationSelection>;
  readonly writeFile: (file: OutputFile) => Promise<OutputWriteResult>;
};
