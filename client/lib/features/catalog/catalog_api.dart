import 'dart:convert'; // jsonDecode

import 'package:http/http.dart' as http; // запросы
import 'package:client/features/catalog/catalog_options.dart';
import 'package:client/features/catalog/program.dart';

const baseUrl = 'http://localhost:8000';

Future<List<Program>> fetchPrograms() async {
  final response = await http.get(Uri.parse('$baseUrl/programs'));
  if (response.statusCode != 200) {
    throw Exception('Ошибка сервера: ${response.statusCode}');
  }
  final list = jsonDecode(response.body) as List;
  return list
      .map((item) => Program.fromJson(item as Map<String, dynamic>))
      .toList();
}

Future<CatalogOptions> fetchCatalogOptions() async {
  final response = await http.get(Uri.parse('$baseUrl/catalog/options'));
  if (response.statusCode != 200) {
    throw Exception('Ошибка сервера: ${response.statusCode}');
  }
  final json = jsonDecode(response.body) as Map<String, dynamic>;
  return CatalogOptions.fromJson(json);
}
