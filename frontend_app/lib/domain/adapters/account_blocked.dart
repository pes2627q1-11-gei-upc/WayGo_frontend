class AccountBlockedException implements Exception {
  const AccountBlockedException(this.message);

  final String message;
}
