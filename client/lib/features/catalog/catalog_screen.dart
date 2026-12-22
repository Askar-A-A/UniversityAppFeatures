import 'package:client/features/auth/profile_button.dart';
import 'package:client/features/catalog/catalog_api.dart';
import 'package:client/features/catalog/catalog_query.dart';
import 'package:client/features/catalog/filters_sheet.dart';
import 'package:client/features/catalog/program.dart';
import 'package:client/features/catalog/program_card.dart';
import 'package:client/features/catalog/program_detail_screen.dart';
import 'package:client/features/start/choice_sheet.dart';
import 'package:client/features/start/start_screen.dart';
import 'package:material_ui/material_ui.dart';

/// The result list: one full-height card per pair, swiped up for the next
/// (like TikTok). More pages load while the user swipes.
class CatalogScreen extends StatefulWidget {
  const CatalogScreen({
    super.key,
    this.countries = const [],
    this.fields = const [],
  });

  static const routeName = 'catalog';

  /// Chosen on the start screen. Empty = all.
  final List<Choice> countries;
  final List<Choice> fields;

  @override
  State<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends State<CatalogScreen> {
  late List<Choice> _countries;
  late List<Choice> _fields;
  late CatalogQuery _query;

  final List<Program> _items = [];
  int _totalPrograms = 0;
  int _totalUniversities = 0;

  /// First page: loading or failed.
  bool _loading = true;
  Object? _error;

  /// Next pages: loading or failed.
  bool _loadingMore = false;
  Object? _moreError;

  /// Grows on every new search. An answer to an older search is ignored,
  /// and the card list starts again from the top.
  int _generation = 0;

  bool get _hasMore => _items.length < _totalPrograms;

  @override
  void initState() {
    super.initState();
    _countries = widget.countries;
    _fields = widget.fields;
    _query = CatalogQuery(
      countryCodes: [for (final c in _countries) c.id],
      fieldIds: [for (final f in _fields) f.id],
    );
    // No setState here: the screen is not built yet, _loading is true.
    _fetchFirstPage();
  }

  /// Clears the list and loads the first page for the current [_query].
  void _reload() {
    setState(() {
      _loading = true;
      _error = null;
      _moreError = null;
      _loadingMore = false;
      _items.clear();
    });
    _fetchFirstPage();
  }

  Future<void> _fetchFirstPage() async {
    final generation = ++_generation;
    try {
      final page = await fetchPrograms(_query);
      if (!mounted || generation != _generation) return;
      setState(() {
        _items.addAll(page.items);
        _totalPrograms = page.totalPrograms;
        _totalUniversities = page.totalUniversities;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  /// Loads the page after the last loaded card.
  Future<void> _loadMore() async {
    if (_loadingMore || !_hasMore || _moreError != null) return;
    final generation = _generation;
    setState(() => _loadingMore = true);
    try {
      final page = await fetchPrograms(_query, offset: _items.length);
      if (!mounted || generation != _generation) return;
      setState(() {
        _items.addAll(page.items);
        _totalPrograms = page.totalPrograms;
        _totalUniversities = page.totalUniversities;
        _loadingMore = false;
      });
    } catch (e) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _moreError = e;
        _loadingMore = false;
      });
    }
  }

  void _retryMore() {
    setState(() {
      _moreError = null;
    });
    _loadMore();
  }

  void _setQuery(CatalogQuery query) {
    _query = query;
    _reload();
  }

  Future<void> _chooseCountries() async {
    final chosen = await pickChoices(
      context,
      title: 'Country',
      allLabel: 'All countries',
      choicesOf: countryChoices,
      current: _countries,
    );
    if (chosen == null) return;
    _countries = chosen;
    _setQuery(_query.withSearch(countryCodes: [for (final c in chosen) c.id]));
  }

  Future<void> _chooseFields() async {
    final chosen = await pickChoices(
      context,
      title: 'Field',
      allLabel: 'All fields',
      choicesOf: fieldChoices,
      current: _fields,
    );
    if (chosen == null) return;
    _fields = chosen;
    _setQuery(_query.withSearch(fieldIds: [for (final f in chosen) f.id]));
  }

  Future<void> _openFilters() async {
    final query = await showModalBottomSheet<CatalogQuery>(
      context: context,
      isScrollControlled: true,
      builder: (context) => FiltersSheet(query: _query),
    );
    if (query != null) _setQuery(query);
  }

  Future<void> _openSorting() async {
    final chosen = await showModalBottomSheet<(SortOption?,)>(
      context: context,
      builder: (context) => SortSheet(current: _query.sort),
    );
    if (chosen == null || chosen.$1 == _query.sort) return;
    _setQuery(_query.withSort(chosen.$1));
  }

  void _openDetails(int index) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => ProgramDetailScreen(
          // the loaded list, so "Next university" knows what comes next
          programIds: [for (final p in _items) p.id],
          index: index,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filters = _query.activeFilters;
    return Scaffold(
      appBar: AppBar(
        title: const Text('PLGRM'),
        actions: [
          IconButton(
            tooltip: 'Filters',
            onPressed: _openFilters,
            icon: Badge(
              isLabelVisible: filters > 0,
              label: Text('$filters'),
              child: const Icon(Icons.tune),
            ),
          ),
          IconButton(
            tooltip: 'Sorting',
            onPressed: _openSorting,
            icon: const Icon(Icons.sort),
          ),
          const ProfileButton(),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Search: the same two choices as on the start screen.
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
            child: Row(
              children: [
                Expanded(
                  child: _SearchChip(
                    icon: Icons.public,
                    label: choiceLabel(
                      _countries,
                      empty: 'All countries',
                      many: 'countries',
                    ),
                    onTap: _chooseCountries,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _SearchChip(
                    icon: Icons.school_outlined,
                    label: choiceLabel(
                      _fields,
                      empty: 'All fields',
                      many: 'fields',
                    ),
                    onTap: _chooseFields,
                  ),
                ),
              ],
            ),
          ),
          if (!_loading && _error == null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
              child: Text(
                resultCountLabel(_totalPrograms, _totalUniversities),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          Expanded(child: _buildResults()),
        ],
      ),
    );
  }

  Widget _buildResults() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return _RetryMessage(
        text: 'Could not load programs:\n$_error',
        onRetry: _reload,
      );
    }
    if (_items.isEmpty) {
      return _EmptyResult(
        hasFilters: _query.activeFilters > 0,
        onResetFilters: () => _setQuery(_query.withoutFilters()),
      );
    }
    return PageView.builder(
      key: ValueKey(_generation), // a new search starts from the first card
      scrollDirection: Axis.vertical,
      itemCount: _items.length + (_hasMore ? 1 : 0),
      onPageChanged: (index) {
        // Load the next page a few cards before the end.
        if (index >= _items.length - 3) _loadMore();
      },
      itemBuilder: (context, index) {
        if (index < _items.length) {
          return ProgramCard(
            program: _items[index],
            onOpen: () => _openDetails(index),
          );
        }
        // The extra last page while more programs are on the way.
        if (_moreError != null) {
          return _RetryMessage(
            text: 'Could not load more programs:\n$_moreError',
            onRetry: _retryMore,
          );
        }
        return const Center(child: CircularProgressIndicator());
      },
    );
  }
}

/// "Explore universities": back to the catalog from boards, however many
/// screens are open on top of it (or to the start screen if there is none).
void exploreUniversities(BuildContext context) {
  Navigator.of(context).popUntil(
    (route) => route.settings.name == CatalogScreen.routeName || route.isFirst,
  );
}

/// "3 options · 2 universities", "1 option · 1 university".
String resultCountLabel(int programs, int universities) {
  final options = programs == 1 ? 'option' : 'options';
  final unis = universities == 1 ? 'university' : 'universities';
  return '$programs $options · $universities $unis';
}

class _SearchChip extends StatelessWidget {
  const _SearchChip({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 18),
      label: Text(label, overflow: TextOverflow.ellipsis),
    );
  }
}

/// Error text with a button that repeats the same request.
class _RetryMessage extends StatelessWidget {
  const _RetryMessage({required this.text, required this.onRetry});

  final String text;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(text, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton(onPressed: onRetry, child: const Text('Try again')),
          ],
        ),
      ),
    );
  }
}

/// Shown when no program matches the chosen conditions.
class _EmptyResult extends StatelessWidget {
  const _EmptyResult({required this.hasFilters, required this.onResetFilters});

  final bool hasFilters;
  final VoidCallback onResetFilters;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'No programs match these conditions.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            if (hasFilters)
              FilledButton(
                onPressed: onResetFilters,
                child: const Text('Reset filters'),
              )
            else
              const Text(
                'Try another country or field above.',
                textAlign: TextAlign.center,
              ),
          ],
        ),
      ),
    );
  }
}
