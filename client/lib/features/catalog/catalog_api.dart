import 'dart:convert'; // jsonDecode

import 'package:http/http.dart' as http; // запросы
import 'package:client/features/catalog/catalog_options.dart';
import 'package:client/features/catalog/catalog_query.dart';
import 'package:client/features/catalog/program.dart';
import 'package:client/features/catalog/program_detail.dart';

const baseUrl = 'http://localhost:8000';

/// One page of programs for [query], starting at [offset].
/// The server returns at most 20 programs per page by default.
Future<ProgramPage> fetchPrograms(CatalogQuery query, {int offset = 0}) async {
  final params = query.toQueryParameters(offset: offset);
  final uri = Uri.parse('$baseUrl/programs')
      .replace(queryParameters: params.isEmpty ? null : params);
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

/// Full card of one program. Throws if it does not exist (404).
Future<ProgramDetail> fetchProgramDetail(int id) async {
  final response = await http.get(Uri.parse('$baseUrl/programs/$id'));
  if (response.statusCode == 404) {
    throw Exception('Программа не найдена');
  }
  if (response.statusCode != 200) {
    throw Exception('Ошибка сервера: ${response.statusCode}');
  }
  final json = jsonDecode(response.body) as Map<String, dynamic>;
  return ProgramDetail.fromJson(json);
}
