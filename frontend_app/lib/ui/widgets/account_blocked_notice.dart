import 'package:flutter/material.dart';

import '../../domain/adapters/account_blocked.dart';
import '../../l10n/localizations.dart';

Future<void> showAccountBlockedNotice(
  BuildContext context,
  AccountBlockedException error,
) => showDialog<void>(
  context: context,
  builder: (context) => AlertDialog(
    icon: const Icon(Icons.block_outlined),
    title: Text(context.l10n.accountBlockedTitle),
    content: Text(
      error.message.trim().isNotEmpty
          ? error.message
          : context.l10n.accountBlockedMessage,
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: Text(context.l10n.close),
      ),
    ],
  ),
);
