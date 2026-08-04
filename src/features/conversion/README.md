# Conversion Feature

Owns conversion planning and FFmpeg-backed execution boundaries.

## Same-format sources

Source container names never decide whether a track is safe to use. AIFF, WAV, and MP3
sources are inspected against the selected compatibility profile for codec, sample rate,
bitrate where applicable, and channel layout before conversion is planned.

When a source filename is identical to its planned output filename, conversion still runs.
The FFmpeg argument builder assigns the virtual source file a distinct workspace name while
preserving its extension, so FFmpeg never attempts an in-place conversion and can still
identify the input format correctly.
