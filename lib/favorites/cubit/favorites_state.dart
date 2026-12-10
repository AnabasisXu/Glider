part of 'favorites_cubit.dart';

class FavoritesState with DataMixin<List<int>>, EquatableMixin {
  const FavoritesState({
    this.status = Status.initial,
    this.data,
    this.exception,
    this.syncEndpoint,
    this.lastSyncedIds,
    this.lastSyncedAt,
    this.syncError,
    this.syncPending = false,
  });

  factory FavoritesState.fromMap(Map<String, dynamic> json) => FavoritesState(
        status: Status.values.byName(json['status'] as String),
        data: (json['data'] as List<dynamic>?)
            ?.map((e) => e as int)
            .toList(growable: false),
        syncEndpoint: json['syncEndpoint'] as String?,
        lastSyncedIds: (json['lastSyncedIds'] as List<dynamic>?)
            ?.map((e) => e as int)
            .toList(growable: false),
        lastSyncedAt: switch (json['lastSyncedAt']) {
          final int milliseconds => DateTime.fromMillisecondsSinceEpoch(
              milliseconds,
              isUtc: true,
            ),
          _ => null,
        },
        syncError: json['syncError'] as String?,
        syncPending: json['syncPending'] as bool? ?? false,
      );

  Map<String, dynamic> toMap() => <String, dynamic>{
        'status': status.name,
        'data': data,
        'syncEndpoint': syncEndpoint,
        'lastSyncedIds': lastSyncedIds,
        'lastSyncedAt': lastSyncedAt?.toUtc().millisecondsSinceEpoch,
        'syncError': syncError,
        'syncPending': syncPending,
      };

  @override
  final Status status;
  @override
  final List<int>? data;
  @override
  final Object? exception;

  /// Upload target; null means server sync is disabled.
  final String? syncEndpoint;

  /// Favorited ids that the last successful upload contained, used to skip
  /// uploads that would not change the remote file.
  final List<int>? lastSyncedIds;

  final DateTime? lastSyncedAt;

  /// Reason of the last failed upload; cleared by the next success.
  final String? syncError;

  /// True while an upload runs or after a failure that still needs a retry.
  final bool syncPending;

  FavoritesState copyWith({
    Status Function()? status,
    List<int>? Function()? data,
    Object? Function()? exception,
    String? Function()? syncEndpoint,
    List<int>? Function()? lastSyncedIds,
    DateTime? Function()? lastSyncedAt,
    String? Function()? syncError,
    bool Function()? syncPending,
  }) =>
      FavoritesState(
        status: status != null ? status() : this.status,
        data: data != null ? data() : this.data,
        exception: exception != null ? exception() : this.exception,
        syncEndpoint: syncEndpoint != null ? syncEndpoint() : this.syncEndpoint,
        lastSyncedIds:
            lastSyncedIds != null ? lastSyncedIds() : this.lastSyncedIds,
        lastSyncedAt: lastSyncedAt != null ? lastSyncedAt() : this.lastSyncedAt,
        syncError: syncError != null ? syncError() : this.syncError,
        syncPending: syncPending != null ? syncPending() : this.syncPending,
      );

  @override
  List<Object?> get props => [
        status,
        data,
        exception,
        syncEndpoint,
        lastSyncedIds,
        lastSyncedAt,
        syncError,
        syncPending,
      ];
}
