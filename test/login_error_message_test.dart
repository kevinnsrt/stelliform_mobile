import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stelliform_mobile/core/network/api_client.dart';
import 'package:stelliform_mobile/core/network/api_endpoints.dart';
import 'package:stelliform_mobile/features/auth/data/auth_repository.dart';

class _LoginErrorAdapter implements HttpClientAdapter {
  _LoginErrorAdapter(this.handler);

  final Future<ResponseBody> Function(RequestOptions options) handler;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) => handler(options);
}

ResponseBody _json(Map<String, dynamic> body, int statusCode) =>
    ResponseBody.fromString(
      jsonEncode(body),
      statusCode,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );

void main() {
  test(
    'Login 401/422 uses generic message while other 422 errors keep details',
    () async {
      final client = ApiClient(
        readToken: () => null,
        httpClientAdapter: _LoginErrorAdapter((options) async {
          if (options.path.endsWith(ApiEndpoints.login)) {
            return _json({
              'message': 'Data yang dikirim tidak valid.',
              'errors': {
                'email': ['Format email tidak valid.'],
              },
            }, 422);
          }
          return _json({
            'message': 'Data yang dikirim tidak valid.',
            'errors': {
              'email': ['Format email tidak valid.'],
            },
          }, 422);
        }),
      );

      final authRepo = AuthRepository(
        apiClient: client,
        enableRemoteSync: true,
      );
      await expectLater(
        () => authRepo.login(email: 'bad', password: 'password123'),
        throwsA(
          isA<ApiException>().having(
            (e) => e.detailedMessage,
            'detailedMessage',
            'Terdapat kesalahan pada data yang Anda masukkan.',
          ),
        ),
      );

      await expectLater(
        () => client.post<Map<String, dynamic>>('/sistem/user', data: {}),
        throwsA(
          isA<ApiException>().having(
            (e) => e.detailedMessage,
            'detailedMessage',
            contains('Format email tidak valid.'),
          ),
        ),
      );

      final offlineAuth = AuthRepository(enableRemoteSync: false);
      await expectLater(
        () =>
            offlineAuth.login(email: 'wrong@dobrakmandiri.id', password: 'bad'),
        throwsA(
          isA<ApiException>().having(
            (e) => e.message,
            'message',
            'Terdapat kesalahan pada data yang Anda masukkan.',
          ),
        ),
      );
    },
  );
}
