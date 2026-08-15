// FVP Alpha 测试页基础冒烟测试。
//
// 测试环境中没有 video plugin，初始化必然失败，但页面应正常渲染
// 出错误分支，不应崩溃。

import 'package:flutter_test/flutter_test.dart';

import 'package:fvp_alpha_test/main.dart';

void main() {
  testWidgets('App 能正常构建并渲染', (WidgetTester tester) async {
    await tester.pumpWidget(const FvpAlphaTestApp());
    await tester.pump(const Duration(seconds: 1));

    // AppBar 标题存在即视为页面骨架正常。
    expect(find.text('FVP Alpha Test'), findsOneWidget);
  });
}
