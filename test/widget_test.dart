import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:git_view/main.dart';

void main() {
  testWidgets('path entry', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Viewer('')));
    expect(find.text('打开'), findsOneWidget);
    expect(find.text('输入本地仓库路径'), findsOneWidget);
  });
}
