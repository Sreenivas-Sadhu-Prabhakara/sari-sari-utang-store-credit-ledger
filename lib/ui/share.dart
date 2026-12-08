import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

/// Hands [text] to the phone's share sheet so the owner can send it from
/// their own chat app. The app itself never sends anything. If the phone has
/// no share sheet the text is copied instead.
Future<void> shareText(
  BuildContext context,
  String text, {
  required String subject,
}) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  try {
    await SharePlus.instance.share(ShareParams(text: text, subject: subject));
  } on Exception {
    await Clipboard.setData(ClipboardData(text: text));
    messenger?.showSnackBar(
      const SnackBar(content: Text('No share sheet here. Copied instead.')),
    );
  }
}

Future<void> copyText(BuildContext context, String text) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  await Clipboard.setData(ClipboardData(text: text));
  messenger?.showSnackBar(
    const SnackBar(content: Text('Copied. Paste it in your chat app.')),
  );
}
