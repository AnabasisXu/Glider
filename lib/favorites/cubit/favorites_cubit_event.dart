part of 'favorites_cubit.dart';

sealed class FavoritesCubitEvent {}

final class FavoritesActionFailedEvent implements FavoritesCubitEvent {
  const FavoritesActionFailedEvent();
}

final class FavoritesExportedEvent implements FavoritesCubitEvent {
  const FavoritesExportedEvent(this.path);

  final String path;
}

final class FavoritesSyncedEvent implements FavoritesCubitEvent {
  const FavoritesSyncedEvent(this.rows);

  final int rows;
}

final class FavoritesSyncFailedEvent implements FavoritesCubitEvent {
  const FavoritesSyncFailedEvent();
}
