import 'package:anime_multi_platform/shared/domain/media_enums.dart';
import 'package:anime_multi_platform/ui/domain/entities/media/media_summary.dart';
import 'package:equatable/equatable.dart';

enum CatalogStatus { initial, loading, success, failure }

class CatalogState extends Equatable {
  const CatalogState({
    this.status = CatalogStatus.initial,
    this.items = const [],
    this.query = '',
    this.format,
    this.category,
    this.sort = 'title,asc',
    this.page = -1,
    this.totalPages = 0,
    this.totalElements = 0,
    this.isLoadingMore = false,
    this.error,
    this.loadMoreError,
  });

  static const Object _unset = Object();

  final CatalogStatus status;
  final List<MediaSummary> items;
  final String query;
  final MediaFormat? format;
  final MediaCategory? category;
  final String sort;
  final int page;
  final int totalPages;
  final int totalElements;
  final bool isLoadingMore;
  final String? error;
  final String? loadMoreError;

  bool get hasMore => page + 1 < totalPages;

  CatalogState copyWith({
    CatalogStatus? status,
    List<MediaSummary>? items,
    String? query,
    Object? format = _unset,
    Object? category = _unset,
    String? sort,
    int? page,
    int? totalPages,
    int? totalElements,
    bool? isLoadingMore,
    Object? error = _unset,
    Object? loadMoreError = _unset,
  }) {
    return CatalogState(
      status: status ?? this.status,
      items: items ?? this.items,
      query: query ?? this.query,
      format: identical(format, _unset) ? this.format : format as MediaFormat?,
      category: identical(category, _unset)
          ? this.category
          : category as MediaCategory?,
      sort: sort ?? this.sort,
      page: page ?? this.page,
      totalPages: totalPages ?? this.totalPages,
      totalElements: totalElements ?? this.totalElements,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      error: identical(error, _unset) ? this.error : error as String?,
      loadMoreError: identical(loadMoreError, _unset)
          ? this.loadMoreError
          : loadMoreError as String?,
    );
  }

  @override
  List<Object?> get props => [
    status,
    items,
    query,
    format,
    category,
    sort,
    page,
    totalPages,
    totalElements,
    isLoadingMore,
    error,
    loadMoreError,
  ];
}
