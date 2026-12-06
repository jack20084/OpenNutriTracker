import 'dart:async';

import 'package:flutter/material.dart';
import 'package:opennutritracker/core/styles/app_palette.dart';
import 'package:opennutritracker/features/home/presentation/widgets/mascot/mascot_context.dart';
import 'package:opennutritracker/features/home/presentation/widgets/mascot/mascot_look.dart';
import 'package:opennutritracker/features/home/presentation/widgets/mascot/mascot_rules.dart';
import 'package:opennutritracker/features/home/presentation/widgets/mascot/penguin_painter.dart';
import 'package:opennutritracker/generated/l10n.dart';

/// The animated penguin that can replace the calorie ring on Home.
///
/// Asks the [director] for a [MascotLook] from the day's progress and the
/// clock, draws it with [PenguinPainter] and shows the matching line in a
/// speech bubble. Re-checks the clock every minute, so the scarf comes off
/// in the evening and the sign appears at 11:00 without a Home reload.
class PenguinMascot extends StatefulWidget {
  final double kcalProgress;
  final bool hasBreakfast;
  final bool hasLunch;
  final bool hasDinner;
  final bool hasSnack;
  final double size;
  final MascotDirector director;

  /// Overrides the clock, for tests and previews.
  final DateTime Function()? clock;

  const PenguinMascot({
    super.key,
    required this.kcalProgress,
    this.hasBreakfast = false,
    this.hasLunch = false,
    this.hasDinner = false,
    this.hasSnack = false,
    this.size = 180,
    this.director = const MascotDirector(),
    this.clock,
  });

  /// Length of one animation loop. Every motion in the painter repeats
  /// within it.
  static const Duration loop = Duration(seconds: 4);

  @override
  State<PenguinMascot> createState() => _PenguinMascotState();
}

class _PenguinMascotState extends State<PenguinMascot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: PenguinMascot.loop,
  );
  Timer? _minuteTimer;

  @override
  void initState() {
    super.initState();
    _minuteTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Respect the system's reduce-motion setting: hold a calm still frame.
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduceMotion) {
      _controller
        ..stop()
        ..value = 0.5;
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _minuteTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  MascotLook _resolveLook() {
    final now = (widget.clock ?? DateTime.now)();
    return widget.director.resolve(
      MascotContext(
        now: now,
        kcalProgress: widget.kcalProgress,
        hasBreakfast: widget.hasBreakfast,
        hasLunch: widget.hasLunch,
        hasDinner: widget.hasDinner,
        hasSnack: widget.hasSnack,
      ),
    );
  }

  String _messageText(BuildContext context, MascotMessage message) {
    final s = S.of(context);
    switch (message) {
      case MascotMessage.hungry:
        return s.mascotMessageHungry;
      case MascotMessage.full:
        return s.mascotMessageFull;
      case MascotMessage.stuffed:
        return s.mascotMessageStuffed;
      case MascotMessage.tea:
        return s.mascotMessageTea;
      case MascotMessage.beg:
        return s.mascotMessageBeg;
    }
  }

  @override
  Widget build(BuildContext context) {
    final look = _resolveLook();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = isDark ? AppPalette.dark : AppPalette.light;
    final textTheme = Theme.of(context).textTheme;
    final message = _messageText(context, look.message);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: widget.size,
          height: widget.size,
          child: CustomPaint(
            painter: PenguinPainter(
              look: look,
              animation: _controller,
              colors: PenguinColors.of(context),
              signText: S.of(context).mascotBegSign,
              growlText: S.of(context).mascotGrowl,
              textStyle: textTheme.labelLarge ?? const TextStyle(),
            ),
          ),
        ),
        const SizedBox(height: 6),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          child: Container(
            key: ValueKey(look.message),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: palette.surfaceMuted,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(
              message,
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium?.copyWith(
                color: palette.textStrong,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
