/// Automatically switch to 8 parallel streams + 4 MiB buffers at or above
/// 50 MB so small transfers stay lean and large files fly with zero toggles.
const int kAutoMaxSpeedThresholdBytes = 50 * 1024 * 1024;

/// Transfer speed presets: Balanced (small files) vs Max Speed (large files).
///
/// Both modes keep full TLS 1.3 encryption and full SHA-256 verification.
class TransferSpeedProfile {
  const TransferSpeedProfile({
    required this.isMaxSpeed,
    required this.flowWindowBytes,
    required this.flowCreditBytes,
    required this.flushEveryBytes,
    required this.laneBatchBytes,
    required this.laneWriteBlock,
    required this.laneMaxInFlight,
    required this.laneStreams,
    required this.socketBufferBytes,
  });

  final bool isMaxSpeed;
  final int flowWindowBytes;
  final int flowCreditBytes;
  final int flushEveryBytes;
  final int laneBatchBytes;
  final int laneWriteBlock;
  final int laneMaxInFlight;
  final int laneStreams;
  final int socketBufferBytes;

  /// Safe everyday profile for files below 50 MB (4 parallel streams).
  static const balanced = TransferSpeedProfile(
    isMaxSpeed: false,
    flowWindowBytes: 2 * 1024 * 1024,
    flowCreditBytes: 1 * 1024 * 1024,
    flushEveryBytes: 1 * 1024 * 1024,
    laneBatchBytes: 1 * 1024 * 1024,
    laneWriteBlock: 1 * 1024 * 1024,
    laneMaxInFlight: 2 * 1024 * 1024,
    laneStreams: 4,
    socketBufferBytes: 256 * 1024,
  );

  /// High-throughput profile for files >= 50 MB (8 streams + 4 MiB buffers).
  static const maxSpeed = TransferSpeedProfile(
    isMaxSpeed: true,
    flowWindowBytes: 24 * 1024 * 1024,
    flowCreditBytes: 4 * 1024 * 1024,
    flushEveryBytes: 4 * 1024 * 1024,
    laneBatchBytes: 4 * 1024 * 1024,
    laneWriteBlock: 4 * 1024 * 1024,
    laneMaxInFlight: 24 * 1024 * 1024,
    laneStreams: 8,
    socketBufferBytes: 4 * 1024 * 1024,
  );

  /// Picks 8 streams + 4 MiB buffers automatically for transfers >= 50 MB,
  /// and 4 streams for smaller transfers.
  static TransferSpeedProfile forTransferBytes(int totalBytes) =>
      totalBytes >= kAutoMaxSpeedThresholdBytes ? maxSpeed : balanced;
}

const String kMaxSpeedNote =
    'Max Speed uses more RAM, CPU, and battery while sending so large files '
    'finish as fast as possible.';
