import 'package:client/features/catalog/catalog_options.dart';
import 'package:client/features/catalog/program.dart';

/// Full card of one university–program pair: GET /programs/{id}.
class ProgramDetail {
  const ProgramDetail({
    required this.id,
    required this.programName,
    required this.degree,
    required this.university,
    required this.country,
    required this.city,
    required this.field,
    required this.photos,
    required this.qs,
    required this.applyUrl,
    required this.life,
    required this.mode,
    required this.alumni,
    required this.future,
    required this.admission,
    required this.cost,
  });

  final int id;
  final String programName;
  final String? degree; // "BSc", "BA"...
  final University university; // here with website
  final Country country;
  final String city;
  final FieldOfStudy field;
  final List<String> photos; // image URLs, may be empty
  final Qs? qs;
  final String? applyUrl;
  final Life life;
  final ModeInfo mode;
  final List<String> alumni;
  final List<String> future;
  final List<AdmissionItem> admission;
  final Cost cost;

  factory ProgramDetail.fromJson(Map<String, dynamic> json) {
    return ProgramDetail(
      id: json['id'] as int,
      programName: json['program_name'] as String,
      degree: json['degree'] as String?,
      university: University.fromJson(
        json['university'] as Map<String, dynamic>,
      ),
      country: Country.fromJson(json['country'] as Map<String, dynamic>),
      city: json['city'] as String,
      field: FieldOfStudy.fromJson(json['field'] as Map<String, dynamic>),
      photos: List<String>.from(json['photos'] as List),
      qs: json['qs'] == null
          ? null
          : Qs.fromJson(json['qs'] as Map<String, dynamic>),
      applyUrl: json['apply_url'] as String?,
      life: Life.fromJson(json['life'] as Map<String, dynamic>),
      mode: ModeInfo.fromJson(json['mode'] as Map<String, dynamic>),
      alumni: List<String>.from(json['alumni'] as List),
      future: List<String>.from(json['future'] as List),
      admission: (json['admission'] as List)
          .map((item) => AdmissionItem.fromJson(item as Map<String, dynamic>))
          .toList(),
      cost: Cost.fromJson(json['cost'] as Map<String, dynamic>),
    );
  }
}

/// The Life section: climate, nature, city, campus, housing, a film.
class Life {
  const Life({
    required this.seasons,
    required this.nature,
    required this.cityType,
    required this.campus,
    required this.housing,
    required this.vibe,
  });

  final List<Season> seasons;
  final List<String> nature; // "parks", "river"...
  final String? cityType;
  final String? campus;

  /// "guaranteed", "not_guaranteed" or null (unknown).
  final String? housing;
  final Vibe? vibe;

  factory Life.fromJson(Map<String, dynamic> json) {
    return Life(
      seasons: (json['seasons'] as List)
          .map((item) => Season.fromJson(item as Map<String, dynamic>))
          .toList(),
      nature: List<String>.from(json['nature'] as List),
      cityType: json['city_type'] as String?,
      campus: json['campus'] as String?,
      housing: json['housing'] as String?,
      vibe: json['vibe'] == null
          ? null
          : Vibe.fromJson(json['vibe'] as Map<String, dynamic>),
    );
  }
}

class Season {
  const Season({
    required this.name,
    required this.months,
    required this.avgTempC,
  });

  final String name; // "winter", "spring"...
  final int months;
  final double avgTempC;

  factory Season.fromJson(Map<String, dynamic> json) {
    return Season(
      name: json['name'] as String,
      months: json['months'] as int,
      // JSON may send 3 or 3.0; num covers both, then make it a double.
      avgTempC: (json['avg_temp_c'] as num).toDouble(),
    );
  }
}

/// A film that shows the place's atmosphere.
class Vibe {
  const Vibe({required this.title, required this.imdbUrl});

  final String title;
  final String? imdbUrl;

  factory Vibe.fromJson(Map<String, dynamic> json) {
    return Vibe(
      title: json['title'] as String,
      imdbUrl: json['imdb_url'] as String?,
    );
  }
}

/// The Mode section. Every value may be unknown.
class ModeInfo {
  const ModeInfo({
    required this.category,
    required this.studyHoursPerWeek,
    required this.holidaysWeeksPerYear,
    required this.durationYears,
  });

  /// "smooth", "balanced", "focused" or null.
  final String? category;
  final int? studyHoursPerWeek;
  final int? holidaysWeeksPerYear;
  final int? durationYears;

  factory ModeInfo.fromJson(Map<String, dynamic> json) {
    return ModeInfo(
      category: json['category'] as String?,
      studyHoursPerWeek: json['study_hours_per_week'] as int?,
      holidaysWeeksPerYear: json['holidays_weeks_per_year'] as int?,
      durationYears: json['duration_years'] as int?,
    );
  }
}

/// One admission requirement, e.g. IELTS 6.5 or Essay Required.
class AdmissionItem {
  const AdmissionItem({
    required this.code,
    required this.label,
    required this.value,
  });

  final String code; // "ielts"
  final String label; // "IELTS"
  final String? value; // "6.5", "Required" or null (no details)

  factory AdmissionItem.fromJson(Map<String, dynamic> json) {
    return AdmissionItem(
      code: json['code'] as String,
      label: json['label'] as String,
      value: json['value'] as String?,
    );
  }
}

/// The Cost section: three parts per year and their total.
/// The server leaves total null if any part is unknown.
class Cost {
  const Cost({
    required this.tuition,
    required this.foodTransport,
    required this.housing,
    required this.total,
  });

  final Money? tuition;
  final Money? foodTransport;
  final Money? housing;
  final Money? total;

  factory Cost.fromJson(Map<String, dynamic> json) {
    return Cost(
      tuition: _money(json['tuition']),
      foodTransport: _money(json['food_transport']),
      housing: _money(json['housing']),
      total: _money(json['total']),
    );
  }
}

/// The same "null or Money" check, written once for the four cost lines.
Money? _money(Object? raw) {
  return raw == null ? null : Money.fromJson(raw as Map<String, dynamic>);
}
