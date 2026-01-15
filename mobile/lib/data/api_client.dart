import 'dart:convert';

import 'package:http/http.dart' as http;

class ApiException implements Exception {
  ApiException(this.message);
  final String message;
  @override
  String toString() => message;
}

class ApiClient {
  ApiClient({required this.baseUrl, required this.deviceToken, http.Client? client})
      : _http = client ?? http.Client();

  final String baseUrl;
  final String deviceToken;
  final http.Client _http;
  static const _timeout = Duration(seconds: 15);

  Map<String, String> get _headers => {'Content-Type': 'application/json', 'X-Device-Token': deviceToken};
  Uri _u(String path, [Map<String, String>? q]) =>
      Uri.parse('${baseUrl.replaceAll(RegExp(r'/+$'), '')}$path').replace(queryParameters: q);

  Future<Map<String, dynamic>> _decode(http.Response r) async {
    if (r.statusCode >= 400) throw ApiException('Server returned ${r.statusCode}');
    return jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> push(List<Map<String, dynamic>> visits, List<Map<String, dynamic>> quiz) async =>
      _decode(await _http
          .post(_u('/sync/push'), headers: _headers, body: jsonEncode({'visits': visits, 'quiz_attempts': quiz}))
          .timeout(_timeout));

  Future<Map<String, dynamic>> pull(String? since) async => _decode(
      await _http.get(_u('/sync/pull', since == null ? null : {'since': since}), headers: _headers).timeout(_timeout));

  /// Online-only: asks the server for an LLM explanation in the HEW's language.
  Future<Map<String, dynamic>> assess(int ageMonths, Map<String, dynamic> findings, String language) async =>
      _decode(await _http
          .post(_u('/assess/child'),
              headers: _headers,
              body: jsonEncode({'age_months': ageMonths, 'findings': findings, 'language': language}))
          .timeout(const Duration(seconds: 12)));
}
