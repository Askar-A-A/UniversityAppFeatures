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
