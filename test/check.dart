import 'dart:io';
import 'package:git_view/repository.dart';

Future<void> main() async {
  final dir = await Directory.systemTemp.createTemp('git view ');
  final r = Repository(dir.path);
  try {
    await r.git(['init', '-b', 'main']);
    await r.git(['config', 'user.name', 'Tester']);
    await r.git(['config', 'user.email', 'test@example.com']);
    Future<void> save(String file) async {
      await File('${dir.path}/$file').writeAsString('内容\n');
      await r.git(['add', file]);
      await r.git(['commit', '-m', file]);
    }

    await save('初始');
    await r.git(['switch', '-c', 'feature']);
    await save('feature');
    await r.git(['switch', 'main']);
    await save('main');
    await r.git(['merge', 'feature', '-m', 'merge']);
    final log = await r.history(null);
    assert(log.length == 4);
    assert(Track.build(log).first.edges.length == 2);
    assert((await r.history('feature')).length == 2);
    assert((await r.patch(log.first)).contains('+内容'));
    final file = File('${dir.path}/main');
    await file.writeAsString('first\n');
    await r.git(['add', 'main']);
    await file.writeAsString('second\n');
    final patch = await r.patch(null);
    assert(patch.contains('+first') && patch.contains('+second'));
    stdout.writeln('Git checks passed');
  } finally {
    await dir.delete(recursive: true);
  }
}
