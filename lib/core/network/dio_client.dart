import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

class ApiException implements Exception {
  final int? status;
  const ApiException(this.status);
}

class DioClient {
  final Dio http;
  DioClient(String url, {Future<String?> Function()? token})
    : http = Dio(
        BaseOptions(
          baseUrl: url,
          connectTimeout: const Duration(seconds: 10),
          receiveTimeout: const Duration(seconds: 20),
        ),
      ) {
    http.interceptors.add(
      InterceptorsWrapper(
        onRequest: (o, h) async {
          if (kDebugMode) debugPrint('${o.method} ${o.uri.host}');
          try {
            final t = await token?.call();
            if (t != null &&
                o.uri.scheme == 'https' &&
                o.uri.origin == Uri.parse(url).origin) {
              o.headers['Authorization'] = 'Bearer $t';
            }
            h.next(o);
          } catch (e) {
            h.reject(DioException(requestOptions: o, error: e));
          }
        },
        onResponse: (r, h) {
          if (kDebugMode) debugPrint('HTTP ${r.statusCode}');
          h.next(r);
        },
      ),
    );
  }
  Future<T?> get<T>(String path) async {
    for (int i = 0; ; i++) {
      try {
        return (await http.get<T>(path)).data;
      } on DioException catch (e) {
        if (i >= 2 ||
            !([502, 503, 504].contains(e.response?.statusCode) ||
                e.type == DioExceptionType.connectionTimeout)) {
          throw ApiException(e.response?.statusCode);
        }
        await Future<void>.delayed(Duration(milliseconds: 300 << i));
      }
    }
  }
}
