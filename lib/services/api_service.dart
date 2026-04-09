import 'dart:convert';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;

class ApiService {
  /// Sobrescreva no build: `--dart-define=API_BASE_URL=https://.../api`
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://contabilizei-poc.onrender.com/api',
  );

  static Future<QueryResponse> sendQuery(String question) async {
    final uri = Uri.parse('$baseUrl/query');
    final body = jsonEncode({'question': question});
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };

    try {
      final response = await http.post(
        uri,
        headers: headers,
        body: body,
        encoding: utf8,
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        return QueryResponse(
          answer: data['answer'] as String? ?? '',
          question: data['question'] as String? ?? question,
          sql: data['sql'] as String? ?? '',
        );
      }

      String detail = response.body;
      try {
        final err = jsonDecode(response.body);
        if (err is Map) {
          final msg = err['error'] ?? err['detail'] ?? err['message'];
          if (msg != null) detail = msg.toString();
        }
      } catch (_) {}
      throw Exception('API retornou ${response.statusCode}: $detail');
    } catch (e) {
      throw Exception(_wrapNetworkError(e));
    }
  }

  static String _wrapNetworkError(Object e) {
    final s = e.toString();
    if (kIsWeb &&
        (s.contains('Failed to fetch') ||
            s.contains('ClientException') ||
            s.contains('NetworkError'))) {
      return 'Navegador bloqueou a chamada (CORS). O back-end no Render precisa enviar '
          'Access-Control-Allow-Origin para a origem do app (ex.: http://localhost:…). '
          'Veja docs/CORS_BACKEND.md. Detalhe técnico: $e';
    }
    return 'Erro ao falar com o servidor: $e';
  }
}

class QueryResponse {
  final String answer;
  final String question;
  final String sql;

  QueryResponse({
    required this.answer,
    required this.question,
    required this.sql,
  });
}
