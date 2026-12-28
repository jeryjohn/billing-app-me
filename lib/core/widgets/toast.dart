import 'package:flutter/material.dart';

enum ToastType { success, failure, warning, info }

/// A single swipe-dismissable message. Undo requires both opt-in and a callback.
void notify(
  BuildContext context,
  String message, {
  ToastType type = ToastType.info,
  bool showUndo = false,
  VoidCallback? onUndo,
  SnackBarAction? action,
}) {
  if (!context.mounted) return;
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  final (icon, background) = switch (type) {
    ToastType.success => (Icons.check_circle_outline, const Color(0xff14653f)),
    ToastType.failure => (Icons.error_outline, const Color(0xffa02637)),
    ToastType.warning => (Icons.warning_amber_rounded, const Color(0xff874407)),
    ToastType.info => (Icons.info_outline, const Color(0xff333053)),
  };
  final undo = showUndo && onUndo != null;
  messenger
    ..removeCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: background,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        duration: Duration(seconds: undo || message.length > 50 ? 6 : 3),
        persist: false,
        content: Row(
          children: [
            Icon(icon, color: Colors.white, size: 22, semanticLabel: type.name),
            const SizedBox(width: 10),
            Expanded(
              child: Text(message, style: const TextStyle(color: Colors.white)),
            ),
          ],
        ),
        action: undo
            ? SnackBarAction(
                label: 'Undo',
                textColor: Colors.white,
                onPressed: () {
                  if (context.mounted) onUndo();
                },
              )
            : action,
      ),
    );
}
