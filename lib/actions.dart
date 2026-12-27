import 'repository.dart';

class Change {
  final String code, file;
  Change(this.code, this.file);
  bool get conflict =>
      const {'DD', 'AU', 'UD', 'UA', 'DU', 'AA', 'UU'}.contains(code);
  bool get staged => !conflict && code[0] != ' ' && code != '??';
  bool get pending => !conflict && code[1] != ' ';
}

class Workspace {
  final String branch, remote, target;
  final List<Change> changes;
  final bool merging;
  Workspace(this.branch, this.remote, this.target, this.changes, this.merging);
  bool get conflicts => changes.any((c) => c.conflict);
  String get destination => '$remote/$target';
}

extension GitActions on Repository {
  Future<Workspace> inspect() async {
    final branch = await git(['symbolic-ref', '--short', 'HEAD']);
    final config = (await git([
          'for-each-ref',
          '--format=%(refname)%00%(upstream:remotename)%00%(upstream:remoteref)',
          'refs/heads/$branch',
        ]))
        .split('\n')
        .firstWhere(
          (s) => s.startsWith('refs/heads/$branch\x00'),
          orElse: () => '',
        )
        .split('\x00');
    final upstream =
        config.length == 3 &&
        config[1].isNotEmpty &&
        config[2].startsWith('refs/heads/');
    final remote = upstream ? config[1] : 'origin';
    final target = upstream ? config[2].substring(11) : branch;
    final raw = await git([
      'status',
      '--porcelain=v1',
      '-z',
      '--no-renames',
      '-uall',
    ]);
    final changes = [
      for (final line in raw.split('\x00'))
        if (line.isNotEmpty) Change(line.substring(0, 2), line.substring(3)),
    ];
    final merging =
        (await git([
          'rev-parse',
          '--quiet',
          '--verify',
          'MERGE_HEAD',
        ]).catchError((_) => '')).isNotEmpty;
    return Workspace(branch, remote, target, changes, merging);
  }

  Future<void> checkBranch(Workspace state) async {
    if (await git(['symbolic-ref', '--short', 'HEAD']) != state.branch) {
      throw StateError('分支已改变，请刷新');
    }
  }

  Future<void> stage(Change c) async {
    await git(['--literal-pathspecs', 'add', '-A', '--', c.file]);
  }

  Future<void> unstage(Change c) async {
    final head = await git([
      'rev-parse',
      '--verify',
      'HEAD',
    ]).catchError((_) => '');
    await git([
      '--literal-pathspecs',
      if (head.isEmpty) ...['rm', '--cached'] else ...['restore', '--staged'],
      '--',
      c.file,
    ]);
  }

  Future<void> resolve(Change c, bool ours) async {
    final stages = await git([
      '--literal-pathspecs',
      'ls-files',
      '-u',
      '-z',
      '--',
      c.file,
    ]);
    if (stages.isEmpty) throw StateError('冲突状态已改变');
    final side = ours ? 2 : 3;
    if (!stages
        .split('\x00')
        .any((line) => line.split('\t').first.endsWith(' $side'))) {
      throw StateError('该版本已删除。请在外部确认删除文件后标记已解决。');
    }
    await git([
      '--literal-pathspecs',
      'checkout',
      ours ? '--ours' : '--theirs',
      '--',
      c.file,
    ]);
    await stage(c);
  }

  Future<String> commitStaged(Workspace w, String message) async {
    if (message.trim().isEmpty) throw StateError('请输入提交说明');
    await checkBranch(w);
    if (w.conflicts) throw StateError("请先解决所有冲突");
    return git(['commit', '-m', message.trim()]);
  }

  Future<String> syncBranch(Workspace w, {required bool push}) async {
    await checkBranch(w);
    if (w.conflicts) throw StateError("请先解决所有冲突");
    final ref = 'refs/heads/${w.target}';
    if (w.merging) throw StateError("请先完成合并");
    if (push) {
      return git([
        'push',
        '--set-upstream',
        '--',
        w.remote,
        'refs/heads/${w.branch}:$ref',
      ]);
    }
    final now = await inspect();
    if (now.changes.isNotEmpty || now.merging) throw StateError('请先提交或清理工作区');
    return git([
      'pull',
      '--no-rebase',
      '--ff',
      '--no-edit',
      '--no-autostash',
      '--',
      w.remote,
      ref,
    ]);
  }
}
