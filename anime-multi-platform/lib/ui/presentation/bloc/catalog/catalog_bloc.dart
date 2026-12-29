import 'dart:async';

import 'package:anime_multi_platform/ui/domain/entities/media/media_summary.dart';
import 'package:anime_multi_platform/ui/domain/usecases/media/get_media_page.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/utils/error_messages.dart';
import '../../../../shared/domain/media_enums.dart';
import 'catalog_event.dart';
import 'catalog_state.dart';

class CatalogBloc extends Bloc<CatalogEvent, CatalogState> {
  CatalogBloc({required this.getMediaPage}) : super(const CatalogState()) {
    on<CatalogStarted>(_onStarted);
    on<CatalogQueryChanged>(_onQueryChanged);
    on<CatalogFormatChanged>(_onFormatChanged);
    on<CatalogCategoryChanged>(_onCategoryChanged);
    on<CatalogFiltersChanged>(_onFiltersChanged);
    on<CatalogSortChanged>(_onSortChanged);
    on<CatalogReloadRequested>(_onReloadRequested);
    on<CatalogNextPageRequested>(_onNextPageRequested);
    on<CatalogRefreshed>(_onRefreshed);
  }

  final GetMediaPage getMediaPage;

  Timer? _searchDebounce;
  String _query = '';
  MediaFormat? _format;
  MediaCategory? _category;
  String _sort = 'title,asc';
  int _requestToken = 0;
  bool _loadingMore = false;

  @override
  Future<void> close() {
    _searchDebounce?.cancel();
    return super.close();
  }

  Future<void> _onStarted(
    CatalogStarted event,
    Emitter<CatalogState> emit,
  ) async {
    _query = event.initialQuery;
    _format = event.initialFormat;
    _category = event.initialCategory;
    _sort = event.initialSort;
    await _loadFirstPage(emit);
  }

  void _onQueryChanged(CatalogQueryChanged event, Emitter<CatalogState> emit) {
    _query = event.query;
    emit(state.copyWith(query: _query));
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 350), () {
      add(const CatalogReloadRequested());
    });
  }

  Future<void> _onFormatChanged(
    CatalogFormatChanged event,
    Emitter<CatalogState> emit,
  ) async {
    _format = event.format;
    _searchDebounce?.cancel();
    await _loadFirstPage(emit);
  }

  Future<void> _onCategoryChanged(
    CatalogCategoryChanged event,
    Emitter<CatalogState> emit,
  ) async {
    _category = event.category;
    _searchDebounce?.cancel();
    await _loadFirstPage(emit);
  }

  Future<void> _onFiltersChanged(
    CatalogFiltersChanged event,
    Emitter<CatalogState> emit,
  ) async {
    _format = event.format;
    _category = event.category;
    _searchDebounce?.cancel();
    await _loadFirstPage(emit);
  }

  Future<void> _onSortChanged(
    CatalogSortChanged event,
    Emitter<CatalogState> emit,
  ) async {
    _sort = event.sort;
    _searchDebounce?.cancel();
    await _loadFirstPage(emit);
  }

  Future<void> _onReloadRequested(
    CatalogReloadRequested event,
    Emitter<CatalogState> emit,
  ) async {
    await _loadFirstPage(emit);
  }

  Future<void> _onRefreshed(
    CatalogRefreshed event,
    Emitter<CatalogState> emit,
  ) async {
    await _loadFirstPage(emit);
  }

  Future<void> _onNextPageRequested(
    CatalogNextPageRequested event,
    Emitter<CatalogState> emit,
  ) async {
    if (_loadingMore ||
        state.status != CatalogStatus.success ||
        !state.hasMore) {
      return;
    }

    _loadingMore = true;
    final token = _requestToken;
    emit(state.copyWith(isLoadingMore: true, loadMoreError: null));

    try {
      final page = await getMediaPage(
        query: _query,
        format: _format,
        category: _category,
        page: state.page + 1,
        size: 24,
        sort: _sort,
      );
      if (token != _requestToken) {
        return;
      }

      final existingIds = state.items.map((item) => item.id).toSet();
      final newItems = page.items
          .where((item) => !existingIds.contains(item.id))
          .toList(growable: false);

      emit(
        state.copyWith(
          items: [...state.items, ...newItems],
          page: page.page,
          totalPages: page.totalPages,
          totalElements: page.totalElements,
          isLoadingMore: false,
          loadMoreError: null,
        ),
      );
    } catch (error) {
      if (token != _requestToken) {
        return;
      }
      emit(
        state.copyWith(
          isLoadingMore: false,
          loadMoreError: messageFromError(error),
        ),
      );
    } finally {
      _loadingMore = false;
    }
  }

  Future<void> _loadFirstPage(Emitter<CatalogState> emit) async {
    final token = ++_requestToken;
    _loadingMore = false;
    emit(
      CatalogState(
        status: CatalogStatus.loading,
        query: _query,
        format: _format,
        category: _category,
        sort: _sort,
      ),
    );

    try {
      final page = await getMediaPage(
        query: _query,
        format: _format,
        category: _category,
        page: 0,
        size: 24,
        sort: _sort,
      );
      if (token != _requestToken) {
        return;
      }

      emit(
        CatalogState(
          status: CatalogStatus.success,
          items: page.items,
          query: _query,
          format: _format,
          category: _category,
          sort: _sort,
          page: page.page,
          totalPages: page.totalPages,
          totalElements: page.totalElements,
        ),
      );
    } catch (error) {
      if (token != _requestToken) {
        return;
      }
      emit(
        CatalogState(
          status: CatalogStatus.failure,
          query: _query,
          format: _format,
          category: _category,
          sort: _sort,
          error: messageFromError(error),
        ),
      );
    }
  }
}

List<MediaSummary> mergeUnique(
  List<MediaSummary> current,
  List<MediaSummary> incoming,
) {
  final ids = current.map((item) => item.id).toSet();
  return [...current, ...incoming.where((item) => !ids.contains(item.id))];
}
