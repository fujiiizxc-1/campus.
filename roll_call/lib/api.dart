import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

typedef RecordData = Map<String, dynamic>;

class ApiError implements Exception {
  const ApiError(this.message);
  final String message;

  @override
  String toString() => message;
}

class RollCallApi {
  RollCallApi(this.client, {required bool isWeb})
    : baseUrl = const String.fromEnvironment(
        'ROLL_CALL_API_URL',
        defaultValue: '',
      ).replaceFirst(RegExp(r'/+$'), ''),
      localHost = !isWeb && defaultTargetPlatform == TargetPlatform.android
          ? '10.0.2.2'
          : '127.0.0.1';

  final http.Client client;
  final String baseUrl;
  final String localHost;
  String? token;

  Future<RecordData> request(
    String method,
    String path, [
    RecordData? data,
  ]) async {
    final request = http.Request(
      method,
      Uri.parse('${baseUrl.isEmpty ? 'http://$localHost:8000' : baseUrl}$path'),
    );
    final sessionToken = token;
    if (sessionToken != null) {
      request.headers['Authorization'] = 'Bearer $sessionToken';
    }
    if (data != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(data);
    }

    try {
      final response = await (() async {
        final streamed = await client.send(request);
        return http.Response.fromStream(streamed);
      })().timeout(const Duration(seconds: 10));
      final decoded = jsonDecode(utf8.decode(response.bodyBytes)) as RecordData;
      if (response.statusCode >= 400) {
        throw ApiError(decoded['error'] as String? ?? 'The request failed.');
      }
      return decoded;
    } on TimeoutException {
      throw const ApiError('The school server took too long to respond.');
    } on http.ClientException {
      throw const ApiError('Could not connect to the school server.');
    } on FormatException {
      throw const ApiError('The school server sent an unreadable response.');
    } on TypeError {
      throw const ApiError('The school server sent an unreadable response.');
    }
  }
}

List<RecordData> records(RecordData data, String key) =>
    (data[key] as List? ?? const []).cast<RecordData>();

String gradeLabel(RecordData data) => data['grade']?.toString() ?? 'Ungraded';
