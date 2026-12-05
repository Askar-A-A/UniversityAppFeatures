class University {
  const University({required this.id, required this.name, this.website});

  final int id;
  final String name;

  /// Only the full card (GET /programs/{id}) sends it; null in the list.
  final String? website;

  factory University.fromJson(Map<String, dynamic> json) {
    return University(
      id: json['id'] as int,
      name: json['name'] as String,
      website: json['website'] as String?,
    );
  }
}

class Money {
  const Money({required this.amount, required this.currency});

  final int amount;
  final String currency;

  factory Money.fromJson(Map<String, dynamic> json) {
    return Money(
      amount: json['amount'] as int,
      currency: json['currency'] as String,
    );
  }
}

class Qs {
  const Qs({
    required this.subject,
    required this.year,
    required this.rankMin,
    required this.rankMax,
  });

  final String? subject;
  final int? year;
  final int rankMin;
  final int rankMax;

  factory Qs.fromJson(Map<String, dynamic> json) {
    final rank = json['rank'] as Map<String, dynamic>;
    return Qs(
      subject: json['subject'] as String?,
      year: json['year'] as int?,
      rankMin: rank['min'] as int,
      rankMax: rank['max'] as int,
    );
  }
}

class Program {
  const Program({
    required this.id,
    required this.programName,
    required this.university,
    required this.qs,
    required this.costPerYear,
  });

  final int id;
  final String programName;
  final University university;

  /// null when the program has no QS subject ranking.
  final Qs? qs;

  /// null when the cost is not known yet.
  final Money? costPerYear;

  factory Program.fromJson(Map<String, dynamic> json) {
    return Program(
      id: json['id'] as int,
      programName: json['program_name'] as String,
      university: University.fromJson(
        json['university'] as Map<String, dynamic>,
      ),
      qs: json['qs'] == null
          ? null
          : Qs.fromJson(json['qs'] as Map<String, dynamic>),
      costPerYear: json['cost_per_year'] == null
          ? null
          : Money.fromJson(json['cost_per_year'] as Map<String, dynamic>),
    );
  }
}

/// One page of GET /programs: counters for the whole result + this page's items.
class ProgramPage {
  const ProgramPage({
    required this.totalPrograms,
    required this.totalUniversities,
    required this.limit,
    required this.offset,
    required this.items,
  });

  final int totalPrograms;
  final int totalUniversities;
  final int limit;
  final int offset;
  final List<Program> items;

  factory ProgramPage.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'] as List;
    return ProgramPage(
      totalPrograms: json['total_programs'] as int,
      totalUniversities: json['total_universities'] as int,
      limit: json['limit'] as int,
      offset: json['offset'] as int,
      items: rawItems
          .map((item) => Program.fromJson(item as Map<String, dynamic>))
          .toList(),
    );
  }
}
