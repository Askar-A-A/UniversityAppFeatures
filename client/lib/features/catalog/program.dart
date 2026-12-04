class University {
  const University({required this.id, required this.name});

  final int id;
  final String name;

  factory University.fromJson(Map<String, dynamic> json) {
    return University(id: json['id'] as int, name: json['name'] as String);
  }
}

class Program {
  const Program({
    required this.id,
    required this.programName,
    required this.university,
  });

  final int id;
  final String programName;
  final University university;

  factory Program.fromJson(Map<String, dynamic> json) {
    return Program(
      id: json['id'] as int,
      programName: json['program_name'] as String,
      university: University.fromJson(
        json['university'] as Map<String, dynamic>,
      ),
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
