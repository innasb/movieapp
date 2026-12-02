import 'dart:async';
import 'package:dio/dio.dart';

/// Maps technical exceptions (Dio, server HTTP codes, timeouts, etc.)
/// into concise, user-friendly messages for UI display.
class ErrorMapper {
  ErrorMapper._();

  static String toUserMessage(Object error) {
    if (error is DioException) {
      return _fromDioException(error);
    }
    if (error is TimeoutException) {
      return 'The request timed out. Please try again.';
    }

    final raw = error.toString();
    if (raw.contains('SocketException') ||
        raw.contains('Failed host lookup') ||
        raw.contains('Network is unreachable')) {
      return 'No internet connection. Please check your network and try again.';
    }
    if (raw.startsWith('Exception: ')) {
      return raw.substring('Exception: '.length);
    }
    return raw.isNotEmpty ? raw : 'Something went wrong. Please try again.';
  }

  static String _fromDioException(DioException e) {
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return 'Connection timed out. Please check your internet and try again.';
      case DioExceptionType.connectionError:
        return 'No internet connection. Please check your network and try again.';
      case DioExceptionType.cancel:
        return 'Request was cancelled.';
      case DioExceptionType.badCertificate:
        return 'Secure connection failed. Please try again later.';
      case DioExceptionType.badResponse:
        final status = e.response?.statusCode;
        if (status == 400 || status == 422) {
          return 'Invalid request. Please try again.';
        }
        if (status == 401 || status == 403) {
          return 'Service authorization failed. Please check your configuration.';
        }
        if (status == 404) {
          return 'The requested content was not found.';
        }
        if (status == 429) {
          return 'Too many requests. Please wait a moment and try again.';
        }
        if (status != null && status >= 500 && status < 600) {
          return 'Server error ($status). Please try again later.';
        }
        return status != null
            ? 'Server returned an error ($status). Please try again.'
            : 'Unexpected server response. Please try again.';
      case DioExceptionType.unknown:
        final msg = e.error?.toString() ?? e.message ?? '';
        if (msg.contains('SocketException') ||
            msg.contains('Failed host lookup') ||
            msg.contains('Network is unreachable')) {
          return 'No internet connection. Please check your network and try again.';
        }
        return 'Network error occurred. Please try again.';
    }
  }
}
