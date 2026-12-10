import 'dart:async';

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/ok_colors.dart';

/// Time a toast stays fully visible before it fades away.
const Duration _kHold = Duration(milliseconds: 1800);

/// Time spent sliding in and out; the sum is the toast's whole lifetime.
const Duration _kFadeIn = Duration(milliseconds: 200);
const Duration _kFadeOut = Duration(milliseconds: 160);

/// Vertical clearance used to drop the toast right below the page header.
const double _kHeaderClearance = kToolbarHeight;

OverlayEntry? _currentToast;

/// Shows [message] as a short-lived strip at the top of the screen.
///
/// Snack bars are anchored to the bottom of the [Scaffold], where they always
/// cover the action buttons that `OkScreen` pins in the thumb zone. Transient
/// feedback therefore drops in from the top instead: it never hides a tap
/// target and needs no knowledge of the current screen's layout.
///
/// A later call replaces the visible message, and the toast dismisses itself
/// (or on tap) after a couple of seconds.
void showOkToast(BuildContext context, String message) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  // Callers may run from a build or layout callback; inserting an overlay
  // entry then would mark the tree dirty mid-frame.
  if (SchedulerBinding.instance.schedulerPhase ==
      SchedulerPhase.persistentCallbacks) {
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _insert(overlay, message);
    });
    return;
  }
  _insert(overlay, message);
}

void _insert(OverlayState overlay, String message) {
  _dismissCurrent();
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (BuildContext context) => _OkToast(
      message: message,
      onDismissed: () {
        if (entry.mounted) entry.remove();
        if (identical(_currentToast, entry)) _currentToast = null;
      },
    ),
  );
  _currentToast = entry;
  overlay.insert(entry);
}

void _dismissCurrent() {
  final entry = _currentToast;
  _currentToast = null;
  if (entry != null && entry.mounted) entry.remove();
}

class _OkToast extends StatefulWidget {
  const _OkToast({required this.message, required this.onDismissed});

  final String message;
  final VoidCallback onDismissed;

  @override
  State<_OkToast> createState() => _OkToastState();
}

class _OkToastState extends State<_OkToast>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: _kFadeIn,
    reverseDuration: _kFadeOut,
  );
  Timer? _hold;
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    _controller.forward();
    _hold = Timer(_kFadeIn + _kHold, _dismiss);
  }

  @override
  void dispose() {
    _hold?.cancel();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _dismiss() async {
    if (_closing || !mounted) return;
    _closing = true;
    _hold?.cancel();
    // Disposing the controller (a newer toast replaced this one) completes the
    // future without an error, so the mounted check below is the real guard.
    await _controller.reverse();
    if (!mounted) return;
    widget.onDismissed();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.ok;
    final curve = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    return Positioned(
      top: MediaQuery.paddingOf(context).top + _kHeaderClearance,
      left: 16,
      right: 16,
      child: FadeTransition(
        opacity: curve,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, -0.18),
            end: Offset.zero,
          ).animate(curve),
          child: Semantics(
            liveRegion: true,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _dismiss,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: c.card,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: c.line2),
                  boxShadow: const <BoxShadow>[
                    BoxShadow(
                      color: Color(0x1F000000),
                      blurRadius: 18,
                      offset: Offset(0, 6),
                    ),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 11, 14, 12),
                  child: Text(
                    widget.message,
                    textAlign: TextAlign.center,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.35,
                      color: c.text,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
