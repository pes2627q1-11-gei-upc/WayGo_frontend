import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../domain/adapters/account_blocked.dart';

/// Recognizes the proposed lockout marker without treating every 403 as a ban.
AccountBlockedException? accountBlockedFromResponse(http.Response response) {
  if (response.statusCode != 403) return null;
  try {
    final body = jsonDecode(utf8.decode(response.bodyBytes));
    if (body is! Map || body['code'] != 'ACCOUNT_BLOCKED') return null;
    final message = body['detail'];
    return AccountBlockedException(
      message is String && message.trim().isNotEmpty
          ? message
          : 'Your account has been blocked.',
    );
  } on FormatException {
    return null;
  }
}
