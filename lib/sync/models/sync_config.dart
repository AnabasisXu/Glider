import 'package:equatable/equatable.dart';

/// Where favorites are uploaded: the full endpoint URL plus the bearer token.
///
/// The endpoint is a single file the server overwrites on every PUT, so the
/// URL itself carries no id and never changes between syncs.
class SyncConfig with EquatableMixin {
  const SyncConfig({required this.endpoint, required this.token});

  /// Parses user input, returning null when it is not a usable target.
  static SyncConfig? tryParse(
      {required String endpoint, required String token}) {
    final uri = Uri.tryParse(endpoint.trim());
    final trimmedToken = token.trim();
    if (uri == null) return null;
    if (uri.scheme != 'http' && uri.scheme != 'https') return null;
    if (!uri.hasAuthority || uri.path.isEmpty) return null;
    if (trimmedToken.isEmpty) return null;
    return SyncConfig(endpoint: uri.toString(), token: trimmedToken);
  }

  final String endpoint;
  final String token;

  @override
  List<Object?> get props => [endpoint, token];
}
