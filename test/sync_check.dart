import 'dart:io';
import 'package:git_view/actions.dart';
import 'package:git_view/repository.dart';

Future<void> main() async {
  final dir = await Directory.systemTemp.createTemp('sync ');
  try {
    Repository make(String name) =>
        Repository(Directory('${dir.path}/$name').createSyncPath());
    final origin = make('remote'), a = make('a'), b = make('b');
    await origin.git(['init', '--bare', '-b', 'main']);
    for (final r in [a, b]) {
      await r.git(['init', '-b', 'main']);
      await r.git(['config', 'user.name', 'Tester']);
      await r.git(['config', 'user.email', 'test@example.com']);
      await r.git(['remote', 'add', 'origin', origin.path]);
    }
    File file(Repository r) => File('${r.path}/中文 [1].txt');
    Future<void> save(Repository r, String text) async {
      await file(r).writeAsString('$text\n');
      final change = (await r.inspect()).changes.single;
      await r.stage(change);
      await r.unstage(change);
      await r.stage(change);
      await r.commitStaged(await r.inspect(), text);
    }

    await save(a, 'base');
    await a.syncBranch(await a.inspect(), push: true);
    await b.syncBranch(await b.inspect(), push: false);
    for (final ours in [true, false]) {
      await save(a, 'local $ours');
      await save(b, 'remote $ours');
      await b.syncBranch(await b.inspect(), push: true);
      try {
        await a.syncBranch(await a.inspect(), push: false);
        throw StateError('expected conflict');
      } on Exception {
        // A divergent pull must report a merge conflict.
      }
      final state = await a.inspect();
      assert(state.merging && state.conflicts);
      await a.resolve(state.changes.single, ours);
      assert(
        (await file(a).readAsString()).trim() ==
            (ours ? 'local $ours' : 'remote $ours'),
      );
      await a.commitStaged(await a.inspect(), 'resolve');
      await a.syncBranch(await a.inspect(), push: true);
      await b.syncBranch(await b.inspect(), push: false);
      assert(
        await a.git(['rev-parse', 'HEAD']) ==
            await b.git(['rev-parse', 'HEAD']),
      );
    }
    stdout.writeln('Sync checks passed');
  } finally {
    await dir.delete(recursive: true);
  }
}

extension on Directory {
  String createSyncPath() {
    createSync();
    return path;
  }
}
