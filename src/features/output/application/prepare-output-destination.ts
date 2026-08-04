import { err, ok, type Result } from '../../../shared/domain/result';
import type { OutputDestination } from '../domain/output-destination';
import type { OutputWriterPort } from './output-writer-port';

export type PrepareOutputDestinationError = {
  readonly type: 'selection_required' | 'selection_cancelled' | 'destination_unavailable';
  readonly message: string;
};

export async function prepareOutputDestination(
  writer: OutputWriterPort,
): Promise<Result<OutputDestination, PrepareOutputDestinationError>> {
  const initialAvailability = await writer.checkDestination();

  if (initialAvailability.status === 'available') {
    return ok(writer.destination);
  }

  if (initialAvailability.reason === 'not_selected') {
    return err({
      type: 'selection_required',
      message: 'Choose an output folder before creating the conversion queue.',
    });
  }

  try {
    const selection = await writer.chooseDestination();
    const replacementAvailability = await writer.checkDestination();

    if (replacementAvailability.status === 'available') {
      return ok(selection.destination);
    }

    return err({
      type: 'destination_unavailable',
      message: 'The selected output folder is unavailable. Choose another output folder.',
    });
  } catch (error) {
    return err({
      type: isSelectionCancelled(error) ? 'selection_cancelled' : 'destination_unavailable',
      message: isSelectionCancelled(error)
        ? 'Output folder selection was cancelled. Choose another output folder to continue.'
        : 'Unable to use the output folder. Choose another output folder.',
    });
  }
}

function isSelectionCancelled(error: unknown): boolean {
  return (
    typeof error === 'object' && error !== null && 'name' in error && error.name === 'AbortError'
  );
}
