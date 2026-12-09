import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Vertical snapping picker that reproduces the web's `WheelPicker`
/// (52px rows, centred selection highlight, faded edges).
class WheelPicker<T> extends StatefulWidget {
  const WheelPicker({
    super.key,
    required this.values,
    required this.value,
    required this.onChanged,
    this.suffix = '',
    this.height = 260,
  });

  final List<T> values;
  final T value;
  final ValueChanged<T> onChanged;
  final String suffix;
  final double height;

  @override
  State<WheelPicker<T>> createState() => _WheelPickerState<T>();
}

class _WheelPickerState<T> extends State<WheelPicker<T>> {
  static const double _itemHeight = 52;

  late FixedExtentScrollController _controller;

  @override
  void initState() {
    super.initState();
    _controller = FixedExtentScrollController(
      initialItem: widget.values.indexOf(widget.value).clamp(0, widget.values.length - 1),
    );
  }

  @override
  void didUpdateWidget(covariant WheelPicker<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) {
      final index = widget.values.indexOf(widget.value);
      if (index >= 0 && index != _controller.selectedItem) {
        _controller.animateToItem(
          index,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: widget.height,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Selection highlight
          Container(
            height: _itemHeight,
            margin: const EdgeInsets.symmetric(horizontal: 24),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
            ),
          ),
          // Fades
          IgnorePointer(
            child: Column(
              children: [
                Container(
                  height: _itemHeight * 1.2,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        AppColors.background,
                        AppColors.background.withValues(alpha: 0),
                      ],
                    ),
                  ),
                ),
                const Spacer(),
                Container(
                  height: _itemHeight * 1.2,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [
                        AppColors.background,
                        AppColors.background.withValues(alpha: 0),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Picker
          ListWheelScrollView.useDelegate(
            controller: _controller,
            itemExtent: _itemHeight,
            perspective: 0.003,
            diameterRatio: 1.6,
            physics: const FixedExtentScrollPhysics(),
            onSelectedItemChanged: (index) =>
                widget.onChanged(widget.values[index]),
            childDelegate: ListWheelChildBuilderDelegate(
              childCount: widget.values.length,
              builder: (context, index) {
                final item = widget.values[index];
                final selected = item == widget.value;
                return Center(
                  child: AnimatedScale(
                    scale: selected ? 1.1 : 0.9,
                    duration: const Duration(milliseconds: 200),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          '$item',
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w600,
                            color: selected
                                ? Colors.white
                                : Colors.white.withValues(alpha: 0.25),
                          ),
                        ),
                        if (widget.suffix.isNotEmpty && selected)
                          Padding(
                            padding: const EdgeInsets.only(left: 8),
                            child: Text(
                              widget.suffix,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: Colors.white.withValues(alpha: 0.6),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
