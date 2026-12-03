import 'auth_exception.dart';

class CustomerApiException extends AuthException {
  const CustomerApiException(this.statusCode, super.message);

  final int statusCode;
}
