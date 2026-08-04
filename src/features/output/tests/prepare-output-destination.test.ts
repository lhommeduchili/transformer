import { describe, expect, it, vi } from 'vitest';

import type { OutputWriterPort } from '../application/output-writer-port';
import { prepareOutputDestination } from '../application/prepare-output-destination';

function writer(overrides: Partial<OutputWriterPort> = {}): OutputWriterPort {
  return {
    destination: { type: 'directory', name: 'DJ USB' },
    checkDestination: () => Promise.resolve({ status: 'available' }),
    chooseDestination: () =>
      Promise.resolve({ destination: { type: 'directory', name: 'Replacement USB' } }),
    writeFile: () => Promise.reject(new Error('Not used by this test.')),
    ...overrides,
  };
}

describe('prepareOutputDestination', () => {
  it('keeps an available destination without opening the picker', async () => {
    const chooseDestination = vi.fn<OutputWriterPort['chooseDestination']>();
    const outputWriter = writer({ chooseDestination });

    await expect(prepareOutputDestination(outputWriter)).resolves.toEqual({
      ok: true,
      value: { type: 'directory', name: 'DJ USB' },
    });
    expect(chooseDestination).not.toHaveBeenCalled();
  });

  it('asks for a replacement when the previous destination no longer exists', async () => {
    const checkDestination = vi
      .fn<OutputWriterPort['checkDestination']>()
      .mockResolvedValueOnce({ status: 'unavailable', reason: 'not_found' })
      .mockResolvedValueOnce({ status: 'available' });
    const chooseDestination = vi
      .fn<OutputWriterPort['chooseDestination']>()
      .mockResolvedValue({ destination: { type: 'directory', name: 'Replacement USB' } });
    const outputWriter = writer({
      destination: { type: 'directory', name: 'Replacement USB' },
      checkDestination,
      chooseDestination,
    });

    await expect(prepareOutputDestination(outputWriter)).resolves.toEqual({
      ok: true,
      value: { type: 'directory', name: 'Replacement USB' },
    });
    expect(chooseDestination).toHaveBeenCalledOnce();
    expect(checkDestination).toHaveBeenCalledTimes(2);
  });

  it('requires an initial destination without opening a redundant picker', async () => {
    const chooseDestination = vi.fn<OutputWriterPort['chooseDestination']>();
    const outputWriter = writer({
      destination: { type: 'directory', name: 'No folder selected' },
      checkDestination: () => Promise.resolve({ status: 'unavailable', reason: 'not_selected' }),
      chooseDestination,
    });

    const result = await prepareOutputDestination(outputWriter);

    expect(result.ok).toBe(false);
    if (result.ok) throw new Error('Expected destination preparation to fail.');
    expect(result.error.type).toBe('selection_required');
    expect(chooseDestination).not.toHaveBeenCalled();
  });

  it('surfaces cancellation as a recoverable replacement prompt', async () => {
    const outputWriter = writer({
      checkDestination: () => Promise.resolve({ status: 'unavailable', reason: 'not_found' }),
      chooseDestination: () => Promise.reject(new DOMException('Cancelled.', 'AbortError')),
    });

    const result = await prepareOutputDestination(outputWriter);

    expect(result.ok).toBe(false);
    if (result.ok) throw new Error('Expected destination preparation to fail.');
    expect(result.error).toMatchObject({ type: 'selection_cancelled' });
    expect(result.error.message).toMatch(/choose another output folder/i);
  });
});
