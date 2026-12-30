import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// The time beside a message where both fit on one line, otherwise below it.
/// Words start at the start and the time ends at the end, whatever the width.
class TextAndTime extends MultiChildRenderObjectWidget {
  TextAndTime({super.key, required Widget text, required Widget time})
    : super(children: [text, time]);

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderTextAndTime(Directionality.of(context));

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderTextAndTime).direction = Directionality.of(
        context,
      );
}

class _Data extends ContainerBoxParentData<RenderBox> {}

class _RenderTextAndTime extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _Data>,
        RenderBoxContainerDefaultsMixin<RenderBox, _Data> {
  _RenderTextAndTime(this._direction);

  static const _gap = 8.0;

  TextDirection _direction;
  set direction(TextDirection value) {
    if (value == _direction) return;
    _direction = value;
    markNeedsLayout();
  }

  RenderBox get _text => firstChild!;
  RenderBox get _time => lastChild!;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _Data) child.parentData = _Data();
  }

  @override
  double computeMinIntrinsicWidth(double height) => math.max(
    _text.getMinIntrinsicWidth(double.infinity),
    _time.getMinIntrinsicWidth(double.infinity),
  );

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _text.getMaxIntrinsicWidth(double.infinity) +
      _gap +
      _time.getMaxIntrinsicWidth(double.infinity);

  double _height(double width) =>
      computeDryLayout(BoxConstraints(maxWidth: width)).height;

  @override
  double computeMinIntrinsicHeight(double width) => _height(width);
  @override
  double computeMaxIntrinsicHeight(double width) => _height(width);

  Size _sizeFor(BoxConstraints constraints, Size text, Size time) {
    final beside = text.width + _gap + time.width;
    return constraints.constrain(
      beside <= constraints.maxWidth
          ? Size(beside, math.max(text.height, time.height))
          : Size(math.max(text.width, time.width), text.height + time.height),
    );
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final loose = BoxConstraints(maxWidth: constraints.maxWidth);
    return _sizeFor(
      constraints,
      _text.getDryLayout(loose),
      _time.getDryLayout(loose),
    );
  }

  @override
  void performLayout() {
    final loose = BoxConstraints(maxWidth: constraints.maxWidth);
    _text.layout(loose, parentUsesSize: true);
    _time.layout(loose, parentUsesSize: true);
    size = _sizeFor(constraints, _text.size, _time.size);
    final rtl = _direction == TextDirection.rtl;
    (_text.parentData! as _Data).offset = Offset(
      rtl ? size.width - _text.size.width : 0,
      0,
    );
    (_time.parentData! as _Data).offset = Offset(
      rtl ? 0 : size.width - _time.size.width,
      size.height - _time.size.height,
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
