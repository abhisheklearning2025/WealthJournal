import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class _ToastHandle {
  final OverlayEntry entry;
  bool removed = false;
  _ToastHandle(this.entry);
  void dispose() {
    if (!removed) {
      removed = true;
      entry.remove();
    }
  }
}

_ToastHandle? _current;

/// Pill toast at bottom-center, shows ~1.9s (matches `.toast`).
void showToast(BuildContext context, String msg) {
  final overlay = Overlay.maybeOf(context);
  if (overlay == null) return;
  final c = context.c;
  _current?.dispose();
  _current = null;
  final entry = OverlayEntry(
    builder: (ctx) => Positioned(
      left: 0,
      right: 0,
      bottom: 96,
      child: IgnorePointer(
        child: Center(
          child: Material(
            color: Colors.transparent,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
              decoration: BoxDecoration(
                color: c.text,
                borderRadius: BorderRadius.circular(999),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.12),
                    blurRadius: 20,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Text(
                msg,
                style: TextStyle(
                  color: c.bg,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  final handle = _ToastHandle(entry);
  _current = handle;
  overlay.insert(entry);
  Future.delayed(const Duration(milliseconds: 1900), () {
    handle.dispose();
    if (_current == handle) {
      _current = null;
    }
  });
}
