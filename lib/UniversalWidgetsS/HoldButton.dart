import 'dart:async';
import 'package:flutter/material.dart';

class HoldButton extends StatefulWidget {
  final Widget child;
  final VoidCallback onHoldComplete;
  final Duration holdDuration;
  final Color backgroundColor;
  final Color disabledColor;
  final bool enabled;

  const HoldButton({
    super.key,
    required this.child,
    required this.onHoldComplete,
    this.holdDuration = const Duration(seconds: 2),
    this.backgroundColor = Colors.green,
    this.disabledColor = Colors.grey,
    this.enabled = true,
  });

  @override
  _HoldButtonState createState() => _HoldButtonState();
}

class _HoldButtonState extends State<HoldButton> {
  Timer? _timer;
  double _scale = 1.0;

  void _startTimer() {
    _timer = Timer(widget.holdDuration, () {
      widget.onHoldComplete();
    });
  }

  void _cancelTimer() {
    if (_timer?.isActive ?? false) {
      _timer!.cancel();
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: widget.enabled
          ? (_) {
              _startTimer();
              setState(() {
                _scale = 0.95;
              });
            }
          : null,
      onTapUp: (_) {
        _cancelTimer();
        setState(() {
          _scale = 1.0;
        });
      },
      onTapCancel: () {
        _cancelTimer();
        setState(() {
          _scale = 1.0;
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 100),
        transform: Matrix4.identity()..scale(_scale),
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 16),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: widget.enabled ? widget.backgroundColor : widget.disabledColor,
          borderRadius: BorderRadius.circular(8),
        ),
        child: widget.child,
      ),
    );
  }

  @override
  void dispose() {
    _cancelTimer();
    super.dispose();
  }
}
