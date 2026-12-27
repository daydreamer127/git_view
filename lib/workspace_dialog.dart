import 'package:flutter/material.dart';
import 'actions.dart';
import 'repository.dart';

class WorkspaceDialog extends StatefulWidget {
  final Repository repo;
  const WorkspaceDialog(this.repo, {super.key});
  @override
  State<WorkspaceDialog> createState() => _WorkspaceDialogState();
}

class _WorkspaceDialogState extends State<WorkspaceDialog> {
  Workspace? data;
  final message = TextEditingController();
  String notice = '';
  bool busy = false, failed = false;
  Repository get repo => widget.repo;
  @override
  void initState() {
    super.initState();
    run();
  }

  @override
  void dispose() {
    message.dispose();
    super.dispose();
  }

  Future<void> run([
    Future<void> Function()? action,
    String success = '',
  ]) async {
    if (busy) return;
    setState(() {
      busy = true;
      failed = false;
      notice = '';
    });
    try {
      await action?.call();
      notice = success;
    } catch (e) {
      failed = true;
      notice = '$e';
    }
    try {
      data = await repo.inspect();
      if (data!.merging && message.text.isEmpty) {
        message.text = '合并 ${data!.destination} 到 ${data!.branch}';
      }
    } catch (e) {
      data = null;
      failed = true;
      notice = '$e';
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> confirm(
    String title,
    String body,
    Future<void> Function() action,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: Text(title),
            content: SingleChildScrollView(child: SelectableText(body)),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('取消'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('确认'),
              ),
            ],
          ),
    );
    if (ok == true && mounted) await run(action, '$title完成');
  }

  Widget row(Change c) {
    final buttons = <Widget>[
      if (c.conflict) ...[
        for (final ours in [true, false])
          OutlinedButton(
            onPressed:
                () => confirm(
                  ours ? '保留本地' : '采用传入版本',
                  '将覆盖 ${c.file} 的整份工作区内容并暂存，未保存的手工合并结果会丢失。',
                  () => repo.resolve(c, ours),
                ),
            child: Text(ours ? '本地' : '传入'),
          ),
        TextButton(
          onPressed:
              () => confirm(
                '标记已解决',
                '请先在编辑器中保存 ${c.file} 并清除冲突标记，或确认已删除该文件。将暂存当前结果。',
                () => repo.stage(c),
              ),
          child: const Text('标记已解决'),
        ),
      ] else ...[
        if (c.staged)
          TextButton(
            onPressed: () => run(() => repo.unstage(c)),
            child: const Text('取消暂存'),
          ),
        if (c.pending)
          TextButton(
            onPressed: () => run(() => repo.stage(c)),
            child: const Text('暂存'),
          ),
      ],
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          SelectableText(
            '${c.conflict
                ? "冲突"
                : c.staged
                ? (c.pending ? "部分暂存" : "已暂存")
                : "未暂存"}   ${c.code}   ${c.file}',
            style: TextStyle(color: c.conflict ? Colors.orangeAccent : null),
          ),
          Wrap(children: buttons),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final w = data;
    return PopScope(
      canPop: !busy,
      child: Dialog(
        insetPadding: const EdgeInsets.all(12),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720, maxHeight: 660),
          child: AbsorbPointer(
            absorbing: busy,
            child: Column(
              children: [
                ListTile(
                  title: const Text('提交与同步'),
                  subtitle: Text(
                    repo.path,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: '刷新状态',
                        onPressed: () => run(),
                        icon: const Icon(Icons.refresh),
                      ),
                      IconButton(
                        tooltip: '关闭',
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                ),
                if (busy)
                  const LinearProgressIndicator()
                else
                  const Divider(height: 1),
                if (notice.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.all(12),
                    constraints: const BoxConstraints(maxHeight: 100),
                    child: SingleChildScrollView(
                      child: SelectableText(
                        notice,
                        style: TextStyle(
                          color:
                              failed
                                  ? Colors.orangeAccent
                                  : Theme.of(context).colorScheme.primary,
                        ),
                      ),
                    ),
                  ),
                if (w != null) ...[
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Wrap(
                      spacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text('${w.branch}  ↔  ${w.destination}'),
                        for (final push in [false, true])
                          OutlinedButton.icon(
                            icon: Icon(
                              push ? Icons.arrow_upward : Icons.arrow_downward,
                              size: 16,
                            ),
                            label: Text(push ? '推送' : '拉取'),
                            onPressed:
                                w.merging ||
                                        w.conflicts ||
                                        (!push && w.changes.isNotEmpty)
                                    ? null
                                    : () => confirm(
                                      push ? '推送' : '拉取',
                                      push
                                          ? '推送 ${w.branch} 已提交的内容至 ${w.destination}。'
                                          : '从 ${w.destination} 拉取并合并到 ${w.branch}，分叉时会创建合并提交。',
                                      () async {
                                        await repo.syncBranch(w, push: push);
                                      },
                                    ),
                          ),
                      ],
                    ),
                  ),
                  if (w.conflicts)
                    const Text(
                      '选择整份文件版本，或在外部编辑后标记已解决。',
                      style: TextStyle(color: Colors.orangeAccent),
                    )
                  else if (w.merging)
                    const Text('冲突已解决，请提交合并结果。')
                  else if (w.changes.isNotEmpty)
                    const Text('请先清理或提交工作区变更再拉取。'),
                  Expanded(
                    child:
                        w.changes.isEmpty
                            ? const Center(child: Text('工作区干净'))
                            : ListView.builder(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 18,
                              ),
                              itemCount: w.changes.length,
                              itemBuilder: (_, i) => row(w.changes[i]),
                            ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: message,
                            maxLines: 3,
                            minLines: 1,
                            decoration: const InputDecoration(hintText: '提交说明'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
                          onPressed:
                              w.conflicts ||
                                      (!w.merging &&
                                          !w.changes.any((c) => c.staged))
                                  ? null
                                  : () => run(() async {
                                    await repo.commitStaged(w, message.text);
                                    message.clear();
                                  }, '提交成功'),
                          child: Text(w.merging ? '完成合并' : '提交暂存项'),
                        ),
                      ],
                    ),
                  ),
                ] else
                  const Spacer(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
