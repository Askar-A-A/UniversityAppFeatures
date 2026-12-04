import 'dart:convert'; // jsonDecode

import 'package:http/http.dart' as http; // запросы
import 'package:client/features/catalog/catalog_options.dart';
import 'package:client/features/catalog/program.dart';

const baseUrl = 'http://localhost:8000';

/// Empty [countryCodes] / [fieldIds] = no filter (all).
/// The server returns at most 20 programs per page by default.
Future<ProgramPage> fetchPrograms({
  List<String> countryCodes = const [],
  List<String> fieldIds = const [],
}) async {
  final query = <String, List<String>>{
    if (countryCodes.isNotEmpty) 'country': countryCodes,
    if (fieldIds.isNotEmpty) 'field': fieldIds,
  };
  final uri = Uri.parse('$baseUrl/programs')
      .replace(queryParameters: query.isEmpty ? null : query);
  final response = await http.get(uri);
  if (response.statusCode != 200) {
    throw Exception('Ошибка сервера: ${response.statusCode}');
  }
  final json = jsonDecode(response.body) as Map<String, dynamic>;
  return ProgramPage.fromJson(json);
}

Future<CatalogOptions> fetchCatalogOptions() async {
  final response = await http.get(Uri.parse('$baseUrl/catalog/options'));
  if (response.statusCode != 200) {
    throw Exception('Ошибка сервера: ${response.statusCode}');
  }
  final json = jsonDecode(response.body) as Map<String, dynamic>;
  return CatalogOptions.fromJson(json);
}
