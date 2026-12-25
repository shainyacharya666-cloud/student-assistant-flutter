import 'dart:convert';

import 'package:http/http.dart' as http;

abstract interface class AiChatService {
  Stream<String> streamResponse({
    required String question,
    required String subject,
    required String studyMode,
    required List<Map<String, String>> context,
  });
}

class AiService implements AiChatService {
  AiService({http.Client? client}) : _client = client ?? http.Client();

  static const _endpoint = String.fromEnvironment('AI_API_URL');
  static const _apiKey = String.fromEnvironment('AI_API_KEY');
  static const _model = String.fromEnvironment(
    'AI_MODEL',
    defaultValue: 'gpt-4o-mini',
  );

  final http.Client _client;

  @override
  Stream<String> streamResponse({
    required String question,
    required String subject,
    required String studyMode,
    required List<Map<String, String>> context,
  }) async* {
    final endpoint = Uri.tryParse(_endpoint);
    if (endpoint == null || !endpoint.hasScheme || !endpoint.hasAuthority) {
      throw const AiException(
        'AI is not configured. Set AI_API_URL to your chat-completions endpoint.',
      );
    }

    final messages = <Map<String, String>>[
      {
        'role': 'system',
        'content':
            'You are a helpful student study assistant. The selected subject '
            'is $subject. Respond using the $studyMode study mode. Be accurate, '
            'clear, and supportive.',
      },
      ...context,
      {'role': 'user', 'content': question},
    ];
    final request = http.Request('POST', endpoint)
      ..headers['Content-Type'] = 'application/json'
      ..headers['Accept'] = 'text/event-stream'
      ..body = jsonEncode({
        'model': _model,
        'stream': true,
        'messages': messages,
      });
    if (_apiKey.isNotEmpty) {
      request.headers['Authorization'] = 'Bearer $_apiKey';
    }

    final response = await _client.send(request);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final responseBody = await response.stream.bytesToString();
      var detail = '';
      try {
        final decoded = jsonDecode(responseBody);
        if (decoded is Map<String, dynamic>) {
          final error = decoded['error'];
          if (error is Map<String, dynamic> && error['message'] is String) {
            detail = error['message'] as String;
          }
        }
      } on FormatException {
        detail = responseBody.trim();
      }
      throw AiException(
        detail.isEmpty
            ? 'The AI service returned status ${response.statusCode}.'
            : 'The AI service could not answer: $detail',
      );
    }

    await for (final line
        in response.stream
            .transform(utf8.decoder)
            .transform(const LineSplitter())) {
      if (!line.startsWith('data:')) continue;
      final data = line.substring(5).trim();
      if (data.isEmpty || data == '[DONE]') continue;

      try {
        final decoded = jsonDecode(data);
        final choices = decoded is Map<String, dynamic>
            ? decoded['choices']
            : null;
        final firstChoice = choices is List && choices.isNotEmpty
            ? choices.first
            : null;
        final delta = firstChoice is Map<String, dynamic>
            ? firstChoice['delta']
            : null;
        final content = delta is Map<String, dynamic> ? delta['content'] : null;
        if (content is String && content.isNotEmpty) yield content;
      } on FormatException catch (error) {
        throw AiException('The AI service sent an invalid response: $error');
      }
    }
  }
}

class AiException implements Exception {
  const AiException(this.message);

  final String message;

  @override
  String toString() => message;
}
