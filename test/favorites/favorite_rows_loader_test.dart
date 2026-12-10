import 'package:flutter_test/flutter_test.dart';
import 'package:glider/favorites/models/favorite_rows_loader.dart';
import 'package:glider/settings/models/favorite_export.dart';
import 'package:glider_domain/glider_domain.dart';

void main() {
  group('loadFavoriteRows', () {
    test('fetches each id once and maps stories and comments', () async {
      final requested = <int>[];
      final items = <int, Item>{
        1: Item(
          id: 1,
          title: 'Show HN: Origami',
          url: Uri.parse('https://origami.example.se/'),
          score: 72,
          username: 'felixlindgren',
          descendantCount: 91,
          type: ItemType.story,
        ),
        2: Item(
          id: 2,
          text: 'A comment without title or url',
          parentId: 1,
          username: 'pg',
          type: ItemType.comment,
        ),
      };

      final rows = await loadFavoriteRows(
        ids: [1, 2],
        batchSize: 1,
        getItem: (id) async {
          requested.add(id);
          return items[id]!;
        },
      );

      expect(requested, [1, 2]);
      expect(rows, hasLength(2));

      expect(rows[0].id, 1);
      expect(rows[0].title, 'Show HN: Origami');
      expect(rows[0].url, 'https://origami.example.se/');
      expect(rows[0].score, 72);
      expect(rows[0].author, 'felixlindgren');
      expect(rows[0].commentCount, 91);
      expect(rows[0].type, 'story');

      expect(rows[1].id, 2);
      expect(rows[1].title, isNull);
      expect(rows[1].url, isNull);
      expect(rows[1].type, 'comment');
      expect(
        rows[1].hackerNewsUrl,
        'https://news.ycombinator.com/item?id=2',
      );
    });

    test('returns no rows for no favorites', () async {
      final rows = await loadFavoriteRows(
        ids: const <int>[],
        getItem: (_) async => throw StateError('should not be called'),
      );

      expect(rows, isEmpty);
      expect(formatFavoritesAsTsv(rows).split('\n'), hasLength(2));
    });
  });
}
