/// Everything that decides which programs the catalog shows and in what
/// order. Search (country, field), Filters and Sorting all change it.
class CatalogQuery {
  const CatalogQuery({
    this.countryCodes = const [],
    this.fieldIds = const [],
    this.mode,
    this.costMax,
    this.costType = CostType.total,
    this.ielts,
    this.sat,
    this.sort,
  });

  /// Empty = all countries.
  final List<String> countryCodes;

  /// Empty = all fields.
  final List<String> fieldIds;

  /// "smooth", "balanced" or "focused"; null = any.
  final String? mode;

  /// Highest cost per year; null = no limit.
  final int? costMax;
  final CostType costType;

  /// The user's own scores: only programs that ask for no more are shown.
  final double? ielts;
  final int? sat;

  /// null = server's default order.
  final SortOption? sort;

  /// How many extra filters are on (the number on the Filters button).
  int get activeFilters => [mode, costMax, ielts, sat].nonNulls.length;

  /// Same search, but without the extra filters (the "Reset" button).
  CatalogQuery withoutFilters() =>
      CatalogQuery(countryCodes: countryCodes, fieldIds: fieldIds, sort: sort);

  /// Same filters, new country or field list (from Search).
  CatalogQuery withSearch({
    List<String>? countryCodes,
    List<String>? fieldIds,
  }) => CatalogQuery(
    countryCodes: countryCodes ?? this.countryCodes,
    fieldIds: fieldIds ?? this.fieldIds,
    mode: mode,
    costMax: costMax,
    costType: costType,
    ielts: ielts,
    sat: sat,
    sort: sort,
  );

  /// Same programs in another order. null = server's default.
  CatalogQuery withSort(SortOption? sort) => CatalogQuery(
    countryCodes: countryCodes,
    fieldIds: fieldIds,
    mode: mode,
    costMax: costMax,
    costType: costType,
    ielts: ielts,
    sat: sat,
    sort: sort,
  );

  /// Query string for GET /programs.
  Map<String, dynamic> toQueryParameters({int offset = 0}) => {
    if (countryCodes.isNotEmpty) 'country': countryCodes,
    if (fieldIds.isNotEmpty) 'field': fieldIds,
    'mode': ?mode,
    if (costMax != null) ...{
      'cost_max': '$costMax',
      'cost_type': costType.apiValue,
    },
    if (ielts != null) 'ielts': '$ielts',
    if (sat != null) 'sat': '$sat',
    if (sort != null) 'sort': sort!.apiValue,
    if (offset > 0) 'offset': '$offset',
  };
}

enum CostType {
  total('total', 'Total'),
  tuition('tuition', 'Tuition only');

  const CostType(this.apiValue, this.label);

  final String apiValue;
  final String label;
}

enum SortOption {
  qsBest('qs_asc', 'QS rank: best first'),
  qsWorst('qs_desc', 'QS rank: lowest first'),
  nameAz('name_asc', 'University: A–Z'),
  nameZa('name_desc', 'University: Z–A'),
  cheapest('cost_asc', 'Cost: low to high'),
  priciest('cost_desc', 'Cost: high to low');

  const SortOption(this.apiValue, this.label);

  final String apiValue;
  final String label;
}
