import 'dart:convert';

import 'package:http/http.dart' as http;

/// The body as JSON. utf8: names and errors may contain non-English letters.
dynamic decodeJson(http.Response response) =>
    jsonDecode(utf8.decode(response.bodyBytes));

/// The server's text from {"detail": "..."}, or a general one.
/// On 422 "detail" is a list of field problems, not a string.
String serverMessage(http.Response response) {
  try {
    final body = decodeJson(response);
    final detail = body is Map ? body['detail'] : null;
    if (detail is String) return detail;
  } on FormatException {
    // not JSON (e.g. an HTML error page from a proxy)
  }
  if (response.statusCode == 422) return 'Please check the fields';
  return 'Server error: ${response.statusCode}';
}
