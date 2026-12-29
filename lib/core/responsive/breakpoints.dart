import 'package:flutter/widgets.dart';

enum ScreenSize { compact, medium, expanded }

abstract final class Breakpoints {
  static const medium = 640.0;
  static const expanded = 1080.0;
  static const contentMaxWidth = 680.0;

  static ScreenSize of(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    if (width >= expanded) return ScreenSize.expanded;
    if (width >= medium) return ScreenSize.medium;
    return ScreenSize.compact;
  }
}
