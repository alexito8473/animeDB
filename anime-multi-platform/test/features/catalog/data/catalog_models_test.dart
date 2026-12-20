import 'package:anime_multi_platform/shared/domain/media_enums.dart';
import 'package:anime_multi_platform/ui/data/models/catalog/catalog_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('MediaSummaryModel', () {
    test('parsea los campos del catálogo', () {
      final model = MediaSummaryModel.fromJson({
        'id': 7,
        'title': 'Berserk',
        'slug': 'berserk',
        'category': 'ANIME',
        'format': 'SERIES',
        'status': 'FINISHED',
        'featured': true,
        'releaseYear': 1997,
        'minAge': 16,
        'episodeDurationMinutes': 24,
        'posterUrl': '/api/images/7/poster',
        'backdropUrl': '/api/images/7/backdrop',
      });

      expect(model.id, 7);
      expect(model.title, 'Berserk');
      expect(model.category, MediaCategory.anime);
      expect(model.format, MediaFormat.series);
      expect(model.featured, isTrue);
      expect(model.releaseYear, 1997);

      final entity = model.toEntity(
        (value) => value == null
            ? null
            : Uri.parse('http://localhost:4000/').resolve(value),
      );
      expect(
        entity.posterUrl.toString(),
        'http://localhost:4000/api/images/7/poster',
      );
      expect(
        entity.backdropUrl.toString(),
        'http://localhost:4000/api/images/7/backdrop',
      );
    });

    test('usa valores de reserva con JSON incompleto', () {
      final model = MediaSummaryModel.fromJson({'posterUrl': ''});

      expect(model.id, 0);
      expect(model.title, 'Sin título');
      expect(model.format, MediaFormat.series);
      expect(model.featured, isFalse);
      expect(
        model
            .toEntity((value) => value == null ? null : Uri.parse(value))
            .posterUrl,
        isNull,
      );
    });
  });

  group('PageModel', () {
    test('parsea una página de Spring', () {
      final page = PageModel.fromJson({
        'content': [
          {'id': 1, 'title': 'Uno', 'slug': 'uno', 'format': 'MOVIE'},
          {'id': 2, 'title': 'Dos', 'slug': 'dos', 'format': 'SERIES'},
        ],
        'number': 0,
        'totalPages': 3,
        'totalElements': 50,
      }, MediaSummaryModel.fromJson);

      expect(page.content, hasLength(2));
      expect(page.number, 0);
      expect(page.totalPages, 3);
      expect(page.totalElements, 50);
    });

    test('tolera una respuesta vacía', () {
      final page = PageModel.fromJson({}, MediaSummaryModel.fromJson);

      expect(page.content, isEmpty);
      expect(page.totalPages, 0);
      expect(page.totalElements, 0);
    });
  });
}
