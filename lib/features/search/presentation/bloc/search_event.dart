part of 'search_bloc.dart';

sealed class SearchEvent extends Equatable {
  const SearchEvent();

  @override
  List<Object?> get props => const <Object?>[];
}

/// Charge les tendances et suggestions affichées avant la première saisie.
class SearchSuggestionsRequested extends SearchEvent {
  const SearchSuggestionsRequested();
}

class SearchQueryChanged extends SearchEvent {
  const SearchQueryChanged(this.query);

  final String query;

  @override
  List<Object?> get props => <Object?>[query];
}

class SearchFilterChanged extends SearchEvent {
  const SearchFilterChanged(this.filter);

  final SearchFilter filter;

  @override
  List<Object?> get props => <Object?>[filter];
}

class SearchCleared extends SearchEvent {
  const SearchCleared();
}
