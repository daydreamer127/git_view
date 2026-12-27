import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:git_view/main.dart';
import 'package:git_view/repository.dart';

class Sample extends Repository {
  Sample(super.path);
  @override
  Future<String> git(List<String> args) async =>
      args.first == 'branch' ? 'main\nfeature/long-branch-name' : '/example';
  @override
  Future<List<Commit>> history(String? branch) async => [
    Commit(
      '123456789abcdef',
      [],
      'Improve layout',
      'Alice',
      '2026-01-01',
      'main',
    ),
  ];
  @override
  Future<String> patch(Commit? c) async => '+added\n-removed';
}

void main() {
  for (final platform in [
    TargetPlatform.linux,
    TargetPlatform.windows,
    TargetPlatform.macOS,
  ]) {
    testWidgets('responsive navigation on $platform', (tester) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      tester.view.physicalSize = const Size(1280, 720);
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark().copyWith(platform: platform),
          home: Viewer('/example', repository: Sample.new),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('+added'), findsOneWidget);
      expect(find.text('main'), findsOneWidget);
      tester.view.physicalSize = const Size(840, 680);
      await tester.pumpAndSettle();
      expect(find.text('提交详情'), findsOneWidget);
      tester.view.physicalSize = const Size(390, 600);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Improve layout'));
      await tester.pumpAndSettle();
      expect(find.text('+added'), findsOneWidget);
      await tester.tap(find.byTooltip('返回历史'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('仓库导航'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('工作区'));
      await tester.pumpAndSettle();
      expect(find.text('工作区变更'), findsOneWidget);
    });
  }
}
