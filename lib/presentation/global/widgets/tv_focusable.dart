import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:purevideo/core/utils/tv_performance.dart';

class TvFocusable extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final ValueChanged<bool>? onFocusChange;
  final BorderRadius borderRadius;
  final bool autofocus;
  final FocusNode? focusNode;
  final Color focusBorderColor;
  final double focusBorderWidth;
  final double focusScale;
  final EdgeInsetsGeometry? padding;
  final bool ensureVisibleOnFocus;
  final double ensureVisibleAlignment;

  const TvFocusable({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.onFocusChange,
    this.borderRadius = const BorderRadius.all(Radius.circular(10)),
    this.autofocus = false,
    this.focusNode,
    this.focusBorderColor = Colors.white,
    this.focusBorderWidth = 2.5,
    this.focusScale = 1.03,
    this.padding,
    this.ensureVisibleOnFocus = true,
    this.ensureVisibleAlignment = 0.38,
  });

  @override
  State<TvFocusable> createState() => _TvFocusableState();
}

class _TvFocusableState extends State<TvFocusable> {
  bool _isFocused = false;

  void _ensureVisibleIfClipped() {
    final child = context.findRenderObject();
    if (child == null || !child.attached) return;

    var needsScroll = false;
    RenderObject? ancestor = child.parent;
    while (ancestor != null) {
      if (ancestor is RenderAbstractViewport && ancestor is RenderBox) {
        final targetRect = MatrixUtils.transformRect(
          child.getTransformTo(ancestor),
          child.paintBounds,
        );
        final viewportRect = ancestor.paintBounds;
        if (targetRect.left < viewportRect.left ||
            targetRect.top < viewportRect.top ||
            targetRect.right > viewportRect.right ||
            targetRect.bottom > viewportRect.bottom) {
          needsScroll = true;
          break;
        }
      }
      ancestor = ancestor.parent;
    }

    // Scrolling a fully visible tile to an alignment on every focus change
    // makes D-pad navigation feel like it is fighting the user.
    if (!needsScroll) return;
    Scrollable.ensureVisible(
      context,
      alignment: widget.ensureVisibleAlignment,
      duration: Duration(milliseconds: TvPerformance.lite ? 80 : 140),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    Widget content = Container(
      padding: widget.padding,
      foregroundDecoration: _isFocused
          ? BoxDecoration(
              borderRadius: widget.borderRadius,
              border: Border.all(
                color: widget.focusBorderColor,
                width: widget.focusBorderWidth,
              ),
            )
          : null,
      child: widget.child,
    );

    if (widget.focusScale != 1.0 && TvPerformance.animateFocusScale) {
      content = AnimatedScale(
        scale: _isFocused ? widget.focusScale : 1.0,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOut,
        child: content,
      );
    }

    return RepaintBoundary(
      child: Material(
        color: Colors.transparent,
        borderRadius: widget.borderRadius,
        child: InkWell(
          focusNode: widget.focusNode,
          autofocus: widget.autofocus,
          borderRadius: widget.borderRadius,
          focusColor: Colors.white.withAlpha(18),
          hoverColor: Colors.white.withAlpha(12),
          onTap: widget.onTap,
          onLongPress: widget.onLongPress,
          onFocusChange: (focused) {
            if (mounted) {
              setState(() => _isFocused = focused);
            }
            widget.onFocusChange?.call(focused);
            if (focused && widget.ensureVisibleOnFocus) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) _ensureVisibleIfClipped();
              });
            }
          },
          child: content,
        ),
      ),
    );
  }
}
