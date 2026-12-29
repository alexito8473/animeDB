import 'package:equatable/equatable.dart';

import '../../../../shared/domain/media_enums.dart';

sealed class CatalogEvent extends Equatable {
  const CatalogEvent();

  @override
  List<Object?> get props => const [];
}

final class CatalogStarted extends CatalogEvent {
  const CatalogStarted({
    this.initialQuery = '',
    this.initialFormat,
    this.initialCategory,
    this.initialSort = 'title,asc',
  });

  final String initialQuery;
  final MediaFormat? initialFormat;
  final MediaCategory? initialCategory;
  final String initialSort;

  @override
  List<Object?> get props => [
    initialQuery,
    initialFormat,
    initialCategory,
    initialSort,
  ];
}

final class CatalogQueryChanged extends CatalogEvent {
  const CatalogQueryChanged(this.query);

  final String query;

  @override
  List<Object?> get props => [query];
}

final class CatalogFormatChanged extends CatalogEvent {
  const CatalogFormatChanged(this.format);

  final MediaFormat? format;

  @override
  List<Object?> get props => [format];
}

final class CatalogCategoryChanged extends CatalogEvent {
  const CatalogCategoryChanged(this.category);

  final MediaCategory? category;

  @override
  List<Object?> get props => [category];
}

final class CatalogFiltersChanged extends CatalogEvent {
  const CatalogFiltersChanged({this.format, this.category});

  final MediaFormat? format;
  final MediaCategory? category;

  @override
  List<Object?> get props => [format, category];
}

final class CatalogSortChanged extends CatalogEvent {
  const CatalogSortChanged(this.sort);

  final String sort;

  @override
  List<Object?> get props => [sort];
}

final class CatalogReloadRequested extends CatalogEvent {
  const CatalogReloadRequested();
}

final class CatalogNextPageRequested extends CatalogEvent {
  const CatalogNextPageRequested();
}

final class CatalogRefreshed extends CatalogEvent {
  const CatalogRefreshed();
}
