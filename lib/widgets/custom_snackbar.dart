import 'dart:async';
import 'package:flutter/material.dart';
import '../l10n/app_strings.dart';
import 'ulvenik_icon.dart';
import '../theme/app_colors.dart';

enum SnackbarType { error, success, warning, info }

class AppSnackbar {
  static void show(
    BuildContext context, {
    required String message,
    required SnackbarType type,
    String? title,
    Duration duration = const Duration(seconds: 3),
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;
    final entry = _SnackbarOverlayEntry(
      message: message,
      title: title,
      type: type,
      duration: duration,
      actionLabel: actionLabel,
      onAction: onAction,
    );
    overlay.insert(entry.overlayEntry);
  }
}

class _SnackbarOverlayEntry {
  final String message;
  final String? title;
  final SnackbarType type;
  final Duration duration;
  final String? actionLabel;
  final VoidCallback? onAction;
  late final OverlayEntry overlayEntry;

  _SnackbarOverlayEntry({
    required this.message,
    required this.title,
    required this.type,
    required this.duration,
    this.actionLabel,
    this.onAction,
  }) {
    overlayEntry = OverlayEntry(
      builder: (context) => _SnackbarWidget(
        message: message,
        title: title,
        type: type,
        duration: duration,
        actionLabel: actionLabel,
        onAction: onAction,
        onDismiss: () {
          if (overlayEntry.mounted) {
            overlayEntry.remove();
          }
          overlayEntry.dispose();
        },
      ),
    );
  }
}

class _SnackbarWidget extends StatefulWidget {
  final String message;
  final String? title;
  final SnackbarType type;
  final Duration duration;
  final String? actionLabel;
  final VoidCallback? onAction;
  final VoidCallback onDismiss;

  const _SnackbarWidget({
    required this.message,
    required this.title,
    required this.type,
    required this.duration,
    this.actionLabel,
    this.onAction,
    required this.onDismiss,
  });

  @override
  State<_SnackbarWidget> createState() => _SnackbarWidgetState();
}

class _SnackbarWidgetState extends State<_SnackbarWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<Offset> _slideAnim;
  late Animation<double> _fadeAnim;
  Timer? _dismissTimer;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );

    // Drop down from top 
    _slideAnim = Tween<Offset>(
      begin: const Offset(0, -1.2),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    ));

    _fadeAnim = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOut),
    );

    _controller.forward();
    _dismissTimer = Timer(widget.duration, _dismiss);
  }

  bool _dismissed = false;
  bool _disposed = false;

  void _dismiss() async {
    if (!mounted || _dismissed || _disposed) return;
    _dismissed = true;
    await _controller.animateBack(0,
        duration: const Duration(milliseconds: 180), curve: Curves.easeIn);
    if (!mounted || _disposed) return;
    widget.onDismiss();
  }

  @override
  void dispose() {
    _disposed = true;
    _dismissTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  Color get _bgColor {
    switch (widget.type) {
      case SnackbarType.error:   return AppColors.errorDestructive;
      case SnackbarType.success: return AppColors.primaryForestGreen;
      case SnackbarType.warning: return AppColors.bronzeAccent;
      case SnackbarType.info:    return AppColors.secondarySage;
    }
  }

  Color get _darkColor {
    return Colors.black.withValues(alpha: 0.15); // Dynamically darkens any base color
  }

  IconData get _icon {
    switch (widget.type) {
      case SnackbarType.error:   return Icons.error_outline_rounded;
      case SnackbarType.success: return Icons.check_rounded;
      case SnackbarType.warning: return Icons.warning_amber_rounded;
      case SnackbarType.info:    return Icons.info_outline_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final safePadding = MediaQuery.of(context).padding;

    return Positioned(
      top: safePadding.top + 16,
      left: 16,
      right: 16,
      child: SlideTransition(
        position: _slideAnim,
        child: FadeTransition(
          opacity: _fadeAnim,
          child: Material(
            color: Colors.transparent,
            child: GestureDetector(
              // Swipe up only: quick dismiss
              onVerticalDragUpdate: (d) {
                if (d.delta.dy < -3) _dismiss();
              },
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  // Main Card
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(top: 16),
                    decoration: BoxDecoration(
                      color: _bgColor,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.3),
                          blurRadius: 16,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: Stack(
                        children: [
                          // Background Blob 1
                          Positioned(
                            bottom: -20,
                            left: -20,
                            child: Container(
                              width: 80,
                              height: 80,
                              decoration: BoxDecoration(
                                color: _darkColor,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                          // Background Blob 2
                          Positioned(
                            bottom: 40,
                            left: 20,
                            child: Container(
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                color: _darkColor,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                          // Background Blob 3
                          Positioned(
                            bottom: 10,
                            left: 70,
                            child: Container(
                              width: 14,
                              height: 14,
                              decoration: BoxDecoration(
                                color: _darkColor,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                          
                          // Content
                          Padding(
                            padding: const EdgeInsets.fromLTRB(68, 16, 20, 16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (widget.title != null) ...[
                                  Text(
                                    context.tr(widget.title!),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 18,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.2,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                ],
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        context.tr(widget.message),
                                        style: TextStyle(
                                          color: Colors.white.withValues(alpha: 0.9),
                                          fontSize: 14,
                                          fontWeight: FontWeight.w500,
                                          height: 1.4,
                                        ),
                                      ),
                                    ),
                                    if (widget.actionLabel != null && widget.onAction != null) ...[
                                      const SizedBox(width: 8),
                                      TextButton(
                                        onPressed: () {
                                          widget.onAction!();
                                          _dismiss();
                                        },
                                        style: TextButton.styleFrom(
                                          foregroundColor: Colors.white,
                                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                          minimumSize: Size.zero,
                                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                        ),
                                        child: Text(
                                          context.tr(widget.actionLabel!),
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 13.5,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ],
                            ),
                          ),
                          
                        ],
                      ),
                    ),
                  ),
                  
                  // Floating Chat Bubble Icon
                  Positioned(
                    top: 0,
                    left: 20,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        // Bubble tail (rotated square)
                        Positioned(
                          bottom: -4,
                          left: 10,
                          child: Transform.rotate(
                            angle: 0.785, // roughly 45 degrees
                            child: Container(
                              width: 16,
                              height: 16,
                              decoration: BoxDecoration(
                                color: _darkColor,
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                          ),
                        ),
                        // Bubble body
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: _darkColor,
                            shape: BoxShape.circle,
                          ),
                          child: Center(
                            child: UlvenikIcon.fromMaterial(
                              _icon,
                              color: Colors.white,
                              size: 26,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
