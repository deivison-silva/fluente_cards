import 'dart:async';

import 'package:flutter/widgets.dart';

/// Rebuilds [builder] with the current time every [interval], so relative
/// labels ("em 9 min", "Boa noite") stay right while the screen is open.
///
/// When [dueAt] is given and still in the future, [onDue] fires once right
/// after that moment (e.g. to load cards that just became due).
class LiveClock extends StatefulWidget {
  const LiveClock({
    super.key,
    required this.builder,
    this.dueAt,
    this.onDue,
    this.interval = const Duration(seconds: 30),
    this.clock = DateTime.now,
  });

  final Widget Function(BuildContext context, DateTime now) builder;
  final DateTime? dueAt;
  final VoidCallback? onDue;
  final Duration interval;
  final DateTime Function() clock;

  @override
  State<LiveClock> createState() => _LiveClockState();
}

class _LiveClockState extends State<LiveClock> {
  Timer? _ticker;
  Timer? _dueTimer;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(widget.interval, (_) {
      if (mounted) setState(() {});
    });
    _scheduleDue();
  }

  @override
  void didUpdateWidget(LiveClock oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.dueAt != widget.dueAt) _scheduleDue();
  }

  void _scheduleDue() {
    _dueTimer?.cancel();
    _dueTimer = null;
    final dueAt = widget.dueAt;
    if (dueAt == null || widget.onDue == null) return;
    final wait = dueAt.difference(widget.clock());
    // Already past: the caller has fresh data for that moment, and firing
    // here could loop if the data's clock disagrees with ours.
    if (wait.isNegative) return;
    // A little slack so the card is surely due when we look.
    _dueTimer = Timer(wait + const Duration(seconds: 1), () {
      if (!mounted) return;
      setState(() {});
      widget.onDue?.call();
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _dueTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, widget.clock());
}
