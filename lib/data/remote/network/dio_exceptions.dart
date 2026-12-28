import 'package:dio/dio.dart';

class DioExceptions implements Exception {
  final String message;

  static const String _resourceNotFoundMessage =
      'We could not find the requested resource. Please check and try again.';
  static const String _serverErrorMessage =
      'Something went wrong on our end. Please try again.';

  DioExceptions.fromDioError(DioException dioError)
      : message = _extractMessage(dioError);

  static String _extractMessage(DioException error) {
    if (error.response?.statusCode != null &&
        error.response!.statusCode! >= 500) {
      return _serverErrorMessage;
    }
    // First, attempt to get the backend 'detail' field
    if (error.response?.data != null) {
      final data = error.response!.data;
      if (data is Map<String, dynamic>) {
        if (data.containsKey('detail')) {
          return _messageFromDetail(data['detail']);
        }
        // fallback to other backend fields
        if (data.containsKey('message')) {
          return data['message'].toString();
        }
        if (data.containsKey('error')) {
          return data['error'].toString();
        }
      }
      // if response data is a string or other type
      return _serverErrorMessage;
    }
    // Next, use Dio's own error message if available
    if (error.type == DioExceptionType.connectionError ||
        error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.receiveTimeout ||
        error.type == DioExceptionType.sendTimeout) {
      return 'Unable to connect. Please check your connection and try again.';
    }
    // Generic fallback
    return "An unknown error occurred. Please contact support.";
  }

  static String _messageFromDetail(dynamic detail) {
    if (detail is Map<String, dynamic>) {
      if (detail['error'] == 'resource_not_found' ||
          detail['status_code'] == 404) {
        return _resourceNotFoundMessage;
      }

      if (detail.containsKey('message')) {
        return detail['message'].toString();
      }

      if (detail.containsKey('error')) {
        return detail['error'].toString();
      }
    }

    final detailMessage = detail.toString();
    if (detailMessage.toLowerCase() == 'internal server error') {
      return _serverErrorMessage;
    }

    return detailMessage;
  }

  @override
  String toString() {
    return message;
  }
}
