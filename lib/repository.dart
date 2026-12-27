import 'dart:convert';
import 'dart:io';

class Commit {
  final String id, subject, author, date, refs;
  final List<String> parents;
  Commit(
    this.id,
    this.parents,
    this.subject,
    this.author,
    this.date,
    this.refs,
  );
}

class Repository {
  final String path;
  Repository(this.path);
  Future<String> git(List<String> args) async {
    final result = await Process.run(
      'git',
      [
        '--no-pager',
        '--no-optional-locks',
        '-c',
        'core.quotePath=false',
        '-C',
        path,
        ...args,
      ],
      stdoutEncoding: null,
      stderrEncoding: null,
      environment: {'GIT_TERMINAL_PROMPT': '0'},
    );
    String decode(dynamic bytes) =>
        utf8.decode(bytes as List<int>, allowMalformed: true).trimRight();
    if (result.exitCode != 0) {
      throw Exception(
        [
          decode(result.stderr),
          decode(result.stdout),
        ].where((s) => s.isNotEmpty).join('\n'),
      );
    }
    return decode(result.stdout);
  }

  Future<List<Commit>> history(String? branch) async {
    final raw = await git([
      'log',
      '--topo-order',
      '-300',
      '--no-show-signature',
      '--format=%H%x00%P%x00%s%x00%an%x00%as%x00%D',
      if (branch == null) '--all' else 'refs/heads/$branch',
      '--',
    ]);
    if (raw.isEmpty) return [];
    return raw.split('\n').map((line) {
      final f = line.split('\x00');
      return Commit(
        f[0],
        f[1].isEmpty ? [] : f[1].split(' '),
        f[2],
        f[3],
        f[4],
        f[5],
      );
    }).toList();
  }

  Future<String> patch(Commit? c) async {
    const flags = ['--no-color', '--no-ext-diff', '--no-textconv'];
    if (c != null) {
      return git([
        'show',
        ...flags,
        '--format=%B',
        '--diff-merges=first-parent',
        c.id,
        '--',
      ]);
    }
    final status = await git(['status', '--short']);
    if (status.isEmpty) return '工作区干净';
    final staged = await git(['diff', ...flags, '--cached']);
    final unstaged = await git(['diff', ...flags]);
    return [
      status,
      if (staged.isNotEmpty) '已暂存\n$staged',
      if (unstaged.isNotEmpty) '未暂存\n$unstaged',
    ].join('\n\n');
  }
}

class Track {
  final int lane;
  final List<(int, int)> edges;
  Track(this.lane, this.edges);
  static List<Track> build(List<Commit> commits) {
    final active = <String>[];
    return commits.map((c) {
      if (!active.contains(c.id)) active.add(c.id);
      final before = [...active];
      final lane = active.indexOf(c.id);
      active.removeAt(lane);
      var insert = lane;
      for (final p in c.parents) {
        if (!active.contains(p)) active.insert(insert++, p);
      }
      return Track(lane, [
        for (var i = 0; i < before.length; i++)
          if (i != lane) (i, active.indexOf(before[i])),
        for (final p in c.parents) (lane, active.indexOf(p)),
      ]);
    }).toList();
  }
}
