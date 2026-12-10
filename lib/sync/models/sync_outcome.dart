/// Result of one upload attempt.
sealed class SyncOutcome {
  const SyncOutcome();
}

final class SyncSuccess extends SyncOutcome {
  const SyncSuccess({required this.bytes, required this.rows});

  /// Payload size as accepted by the server.
  final int bytes;

  /// Number of favorite rows in the payload, header excluded.
  final int rows;
}

final class SyncFailure extends SyncOutcome {
  const SyncFailure(this.message);

  /// Short reason shown in settings: `HTTP 401`, `timeout`, or the thrown error.
  final String message;
}
