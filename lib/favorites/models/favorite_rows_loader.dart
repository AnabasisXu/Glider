import 'package:glider/settings/models/favorite_export.dart';
import 'package:glider_domain/glider_domain.dart';

/// Fetches the favorited items in bounded batches and maps them to export rows.
///
/// Comments are included even though they have no title or URL: their row keeps
/// the id and the Hacker News discussion link, which is all a comment has.
Future<List<FavoriteExportRow>> loadFavoriteRows({
  required Iterable<int> ids,
  required Future<Item> Function(int id) getItem,
  int batchSize = 10,
}) async {
  final idList = ids.toList(growable: false);
  final rows = <FavoriteExportRow>[];

  for (var start = 0; start < idList.length; start += batchSize) {
    final batch = idList.sublist(
      start,
      (start + batchSize).clamp(0, idList.length),
    );
    final items = await Future.wait(batch.map(getItem));
    rows.addAll(items.map(_toRow));
  }

  return rows;
}

FavoriteExportRow _toRow(Item item) => FavoriteExportRow(
      id: item.id,
      title: item.title,
      url: item.url?.toString(),
      score: item.score,
      author: item.username,
      commentCount: item.descendantCount,
      type: item.type?.name,
    );
