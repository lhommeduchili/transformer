# Output Feature

Owns destination selection and locally writing converted files.

## Destination recovery

Before a conversion queue is created, the application checks the active output destination.
Browser directory handles are verified without creating a probe file, and the Electron bridge
checks that its opaque directory token still resolves to a directory. A destination that was
moved, deleted, or lost permission is cleared before any conversion begins.

When a previously selected destination is unavailable, the application asks the user to choose
another folder. If selection is cancelled or the replacement is unavailable, it surfaces a
recoverable error and does not create the queue. Browser-download fallback is always available.

Directory access remains isolated behind `OutputWriterPort`; UI components only present the
selection and recovery state.
