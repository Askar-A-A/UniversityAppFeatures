class Country {
  const Country({required this.code, required this.name});

  final String code;
  final String name;

  factory Country.fromJson(Map<String, dynamic> json) {
    return Country(code: json['code'] as String, name: json['name'] as String);
  }
}

class FieldOfStudy {
  const FieldOfStudy({required this.id, required this.name});

  final String id;
  final String name;

  factory FieldOfStudy.fromJson(Map<String, dynamic> json) {
    return FieldOfStudy(id: json['id'] as String, name: json['name'] as String);
  }
}

class CatalogOptions {
  const CatalogOptions({required this.countries, required this.fields});

  final List<Country> countries;
  final List<FieldOfStudy> fields;

  factory CatalogOptions.fromJson(Map<String, dynamic> json) {
    final rawCountry = json['countries'] as List;
    final rawFieldOfStudy = json['fields'] as List;
    return CatalogOptions(
      countries: rawCountry
          .map((item) => Country.fromJson(item as Map<String, dynamic>))
          .toList(),
      fields: rawFieldOfStudy
          .map((item) => FieldOfStudy.fromJson(item as Map<String, dynamic>))
          .toList(),
    );
  }
}
