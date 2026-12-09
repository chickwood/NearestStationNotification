import 'dart:async';

import 'package:material_ui/material_ui.dart';

class OverflowScrollHintWidget extends StatefulWidget {
  const OverflowScrollHintWidget({
    super.key,
    required this.controller,
    required this.child,
    this.repeatOnOverflow = false,
  });

  final ScrollController controller;
  final Widget child;
  final bool repeatOnOverflow;

  @override
  State<OverflowScrollHintWidget> createState() =>
      _OverflowScrollHintWidgetState();
}

class _OverflowScrollHintWidgetState extends State<OverflowScrollHintWidget>
    with SingleTickerProviderStateMixin {
  static const _hintDuration = Duration(milliseconds: 2400);
  static const _fadeDuration = Duration(milliseconds: 250);
  static const _motionDuration = Duration(milliseconds: 450);
  static const _scrollThreshold = 0.5;

  late final AnimationController _motionController;
  late final Animation<double> _verticalOffset;
  Timer? _hintTimer;
  bool _isOverflowing = false;
  bool _hasShownHint = false;
  bool _hintVisible = false;
  bool _measureScheduled = false;

  @override
  void initState() {
    super.initState();
    _motionController = AnimationController(
      vsync: this,
      duration: _motionDuration,
    );
    _verticalOffset = Tween<double>(begin: 0, end: 5).animate(
      CurvedAnimation(parent: _motionController, curve: Curves.easeInOut),
    );
    widget.controller.addListener(_handleScroll);
    _scheduleOverflowCheck();
  }

  @override
  void didUpdateWidget(covariant OverflowScrollHintWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_handleScroll);
      widget.controller.addListener(_handleScroll);
      _isOverflowing = false;
      _hasShownHint = false;
      _scheduleOverflowCheck();
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_handleScroll);
    _hintTimer?.cancel();
    _motionController.dispose();
    super.dispose();
  }

  void _scheduleOverflowCheck() {
    if (_measureScheduled) return;
    _measureScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _measureScheduled = false;
      _updateOverflow();
    });
  }

  void _updateOverflow() {
    if (!mounted || !widget.controller.hasClients) return;

    final position = widget.controller.position;
    final overflowing =
        position.maxScrollExtent > position.minScrollExtent + _scrollThreshold;
    if (overflowing == _isOverflowing) return;

    setState(() => _isOverflowing = overflowing);
    if (!overflowing) return;

    if (!_hasShownHint || widget.repeatOnOverflow) {
      _hasShownHint = true;
      _showHint();
    }
  }

  void _handleScroll() {
    if (!widget.controller.hasClients) return;
    final position = widget.controller.position;
    if (position.pixels > position.minScrollExtent + _scrollThreshold) {
      _hideHint();
    }
  }

  void _showHint() {
    _hintTimer?.cancel();
    if (!_hintVisible) setState(() => _hintVisible = true);
    _motionController.repeat(reverse: true);
    _hintTimer = Timer(_hintDuration, _hideHint);
  }

  void _hideHint() {
    _hintTimer?.cancel();
    _hintTimer = null;
    _motionController.stop();
    _motionController.reset();
    if (_hintVisible && mounted) setState(() => _hintVisible = false);
  }

  @override
  Widget build(BuildContext context) {
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: (notification) {
        if (notification.depth == 0) _scheduleOverflowCheck();
        return false;
      },
      child: Stack(
        alignment: Alignment.bottomCenter,
        children: [
          Positioned.fill(child: widget.child),
          Positioned.fill(
            child: Align(
              alignment: Alignment.bottomCenter,
              child: IgnorePointer(
                child: ExcludeSemantics(
                  child: AnimatedOpacity(
                    opacity: _hintVisible ? 1 : 0,
                    duration: _fadeDuration,
                    child: AnimatedBuilder(
                      animation: _verticalOffset,
                      child: Icon(
                        Icons.keyboard_double_arrow_up,
                        size: 40,
                        color: Colors.grey.shade600,
                      ),
                      builder: (_, child) => Transform.translate(
                        offset: Offset(0, _verticalOffset.value),
                        child: child,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
