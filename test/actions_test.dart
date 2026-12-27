import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:git_view/repository.dart';
import 'package:git_view/workspace_dialog.dart';

class Demo extends Repository {
  Demo() : super('/demo');
  String status = '?? example.txt\x00';
  @override
  Future<String> git(List<String> args) async {
    switch (args.first) {
      case 'symbolic-ref':
        return 'main';
      case 'status':
        return status;
      case '--literal-pathspecs':
        status = 'A  example.txt\x00';
        break;
      case 'commit':
        status = '';
        break;
    }
    return '';
  }
}

void main() {
  testWidgets('stage, commit and cancel push', (tester) async {
    final repo = Demo();
    await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: WorkspaceDialog(repo))),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('暂存'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'first');
    await tester.tap(find.text('提交暂存项'));
    await tester.pumpAndSettle();
    expect(find.text('提交成功'), findsOneWidget);
    await tester.tap(find.text('推送'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(find.text('工作区干净'), findsOneWidget);
  });
}
