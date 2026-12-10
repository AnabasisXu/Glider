import 'dart:async';

import 'package:bloc_presentation/bloc_presentation.dart';
import 'package:clock/clock.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:glider/common/extensions/bloc_base_extension.dart';
import 'package:glider/common/mixins/data_mixin.dart';
import 'package:glider/common/models/status.dart';
import 'package:glider/favorites/models/favorite_rows_loader.dart';
import 'package:glider/settings/models/favorite_export.dart';
import 'package:glider/sync/models/sync_config.dart';
import 'package:glider/sync/models/sync_outcome.dart';
import 'package:glider/sync/sync_service.dart';
import 'package:glider/sync/sync_token_store.dart';
import 'package:glider_domain/glider_domain.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';

part 'favorites_cubit_event.dart';
part 'favorites_state.dart';

class FavoritesCubit extends HydratedCubit<FavoritesState>
    with BlocPresentationMixin<FavoritesState, FavoritesCubitEvent> {
  FavoritesCubit(
    this._itemInteractionRepository,
    this._itemRepository,
    this._syncService,
    this._syncTokenStore,
  ) : super(const FavoritesState()) {
    _favoriteIdsSubscription =
        _itemInteractionRepository.favoritedStream.listen(
      (itemIds) {
        safeEmit(
          state.copyWith(
            status: () => Status.success,
            data: () => itemIds,
            exception: () => null,
          ),
        );
        _scheduleAutoSync(itemIds);
      },
      // ignore: avoid_types_on_closure_parameters
      onError: (Object exception) => safeEmit(
        state.copyWith(
          status: () => Status.failure,
          exception: () => exception,
        ),
      ),
    );
  }

  final ItemInteractionRepository _itemInteractionRepository;
  final ItemRepository _itemRepository;
  final SyncService _syncService;
  final SyncTokenStore _syncTokenStore;

  /// Number of favorites fetched concurrently when exporting, to bound the
  /// load placed on the Hacker News API for large favorite collections.
  static const int _exportBatchSize = 10;

  /// Collapses bursts of favorite changes (a batch of unfavorites, the initial
  /// stream emission) into one upload.
  static const Duration _autoSyncDebounce = Duration(seconds: 3);

  /// Platform channel used to hand the export off to native code, which
  /// writes it to the public Downloads directory.
  static const MethodChannel _exportChannel =
      MethodChannel('nl.viter.glider/export');

  /// Fixed export filename. Reusing the same name means external sync tooling
  /// can rely on a stable path (`Download/glider_favorites.tsv`).
  static const String _exportFileName = 'glider_favorites.tsv';

  late final StreamSubscription<List<int>> _favoriteIdsSubscription;

  Timer? _autoSyncTimer;

  Future<void> load() async {
    safeEmit(
      state.copyWith(status: () => Status.loading),
    );
    await _itemInteractionRepository.getFavoritedIds();
  }

  Future<void> exportFavorites() async {
    final ids = await _itemInteractionRepository.favoritedStream.first;
    if (ids.isEmpty) return;

    try {
      final rows = await loadFavoriteRows(
        ids: ids,
        getItem: _itemRepository.getItem,
        batchSize: _exportBatchSize,
      );

      final path = await _exportChannel.invokeMethod<String>(
        'exportToDownloads',
        <String, String>{
          'fileName': _exportFileName,
          'content': formatFavoritesAsTsv(rows),
        },
      );
      emitPresentation(FavoritesExportedEvent(path ?? _exportFileName));
    } on Object {
      emitPresentation(const FavoritesActionFailedEvent());
    }
  }

  /// Stores the target and uploads once, so saving the form doubles as a test.
  Future<void> configureSync(SyncConfig config) async {
    await _syncTokenStore.write(config.token);
    safeEmit(
      state.copyWith(
        syncEndpoint: () => config.endpoint,
        syncError: () => null,
        syncPending: () => true,
      ),
    );
    await syncNow();
  }

  Future<void> disableSync() async {
    _autoSyncTimer?.cancel();
    await _syncTokenStore.clear();
    safeEmit(
      state.copyWith(
        syncEndpoint: () => null,
        lastSyncedIds: () => null,
        lastSyncedAt: () => null,
        syncError: () => null,
        syncPending: () => false,
      ),
    );
  }

  /// Uploads every favorite as one TSV, replacing the server-side file.
  Future<void> syncNow() async {
    final endpoint = state.syncEndpoint;
    if (endpoint == null) return;

    final token = await _syncTokenStore.read();
    if (token == null) {
      _emitSyncFailure(const SyncFailure('missing token'));
      return;
    }

    final ids = await _itemInteractionRepository.favoritedStream.first;
    if (ids.isEmpty) return;

    safeEmit(
      state.copyWith(
        syncPending: () => true,
        syncError: () => null,
      ),
    );

    try {
      final rows = await loadFavoriteRows(
        ids: ids,
        getItem: _itemRepository.getItem,
        batchSize: _exportBatchSize,
      );
      final outcome = await _syncService.upload(
        config: SyncConfig(endpoint: endpoint, token: token),
        tsv: formatFavoritesAsTsv(rows),
      );

      switch (outcome) {
        case SyncSuccess(:final rows):
          safeEmit(
            state.copyWith(
              syncPending: () => false,
              lastSyncedIds: () => ids,
              lastSyncedAt: () => clock.now(),
              syncError: () => null,
            ),
          );
          emitPresentation(FavoritesSyncedEvent(rows));
        case final SyncFailure failure:
          _emitSyncFailure(failure);
      }
    } on Object catch (error) {
      _emitSyncFailure(SyncFailure(error.toString()));
    }
  }

  void _emitSyncFailure(SyncFailure failure) {
    safeEmit(
      state.copyWith(
        syncPending: () => false,
        syncError: () => failure.message,
      ),
    );
    emitPresentation(const FavoritesSyncFailedEvent());
  }

  /// Uploads after a pause in favorite edits, skipping uploads that would not
  /// change the remote file.
  void _scheduleAutoSync(List<int> ids) {
    if (state.syncEndpoint == null) return;
    if (!state.syncPending && listEquals(ids, state.lastSyncedIds)) return;

    _autoSyncTimer?.cancel();
    _autoSyncTimer = Timer(_autoSyncDebounce, () => unawaited(syncNow()));
  }

  @override
  FavoritesState? fromJson(Map<String, dynamic> json) =>
      FavoritesState.fromMap(json);

  @override
  Map<String, dynamic>? toJson(FavoritesState state) =>
      state.status == Status.success || state.syncEndpoint != null
          ? state.toMap()
          : null;

  @override
  Future<void> close() async {
    _autoSyncTimer?.cancel();
    await _favoriteIdsSubscription.cancel();
    return super.close();
  }
}
