import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Reports [height] as its child's intrinsic height, so an [Expanded] child
/// of an [IntrinsicHeight] column grows into the space the other children
/// leave, but never below [height].
///
/// Use it for artwork that scales to fit, such as a [FittedBox], whose own
/// intrinsic height would otherwise reserve its full size and push the rest
/// of the column off screen.
class FlexibleIntrinsicHeight extends SingleChildRenderObjectWidget {
  const FlexibleIntrinsicHeight({super.key, required this.height, super.child});

  /// The least height the child takes before its column starts to scroll.
  final double height;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      RenderFlexibleIntrinsicHeight(height);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderFlexibleIntrinsicHeight renderObject,
  ) => renderObject.height = height;
}

/// The render object for [FlexibleIntrinsicHeight].
class RenderFlexibleIntrinsicHeight extends RenderProxyBox {
  RenderFlexibleIntrinsicHeight(this._height);

  double _height;
  set height(double value) {
    if (value == _height) return;
    _height = value;
    markNeedsLayout();
  }

  @override
  double computeMinIntrinsicHeight(double width) => _height;

  @override
  double computeMaxIntrinsicHeight(double width) => _height;
}
