import 'workspace_dialog.dart';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'repository.dart';

const mint = Color(0xff63e3bc),
    panel = Color(0xff171e2a),
    bg = Color(0xff101520),
    muted = Color(0xff9aaabe);
const colors = [mint, Color(0xffa995ff), Color(0xffffbf71), Color(0xff6bbaff)];
void main(List<String> args) => runApp(
  MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'Git View',
    theme: ThemeData.dark().copyWith(
      scaffoldBackgroundColor: bg,
      dividerColor: const Color(0xff303947),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          minimumSize: const Size(68, 42),
        ),
      ),
      colorScheme: const ColorScheme.dark(primary: mint, surface: panel),
      inputDecorationTheme: const InputDecorationTheme(
        filled: true,
        fillColor: panel,
        border: OutlineInputBorder(borderSide: BorderSide.none),
        isDense: true,
      ),
    ),
    home: Viewer(args.isEmpty ? Directory.current.path : args.first),
  ),
);

class Viewer extends StatefulWidget {
  final String initial;
  final Repository Function(String) repository;
  const Viewer(this.initial, {super.key, this.repository = Repository.new});
  @override
  State<Viewer> createState() => _ViewerState();
}

class _ViewerState extends State<Viewer> {
  late final path = TextEditingController(text: widget.initial);
  final navKey = GlobalKey<ScaffoldState>();
  final pathFocus = FocusNode(), searchFocus = FocusNode();
  bool showDetail = false;
  final search = TextEditingController();
  Repository? repo;
  List<String> branches = [];
  List<Commit> commits = [];
  List<Track> tracks = [];
  String? branch, error;
  Commit? selected;
  Future<String>? diff;
  bool busy = false;
  int generation = 0;
  @override
  void initState() {
    super.initState();
    if (widget.initial.isNotEmpty) load();
  }

  @override
  void dispose() {
    pathFocus.dispose();
    searchFocus.dispose();
    path.dispose();
    search.dispose();
    super.dispose();
  }

  Future<void> load([String? filter]) async {
    final token = ++generation;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final root = await widget.repository(path.text).git([
        'rev-parse',
        '--show-toplevel',
      ]);
      final next = widget.repository(root);
      final names = await next.git([
        'branch',
        '--list',
        '--format=%(refname:lstrip=2)',
      ]);
      final items = await next.history(filter);
      if (!mounted || token != generation) return;
      setState(() {
        showDetail = false;
        repo = next;
        path.text = root;
        branches = names.isEmpty ? [] : names.split('\n');
        branch = filter;
        commits = items;
        tracks = Track.build(items);
        search.clear();
        selected = items.firstOrNull;
        diff = next.patch(selected);
      });
    } catch (e) {
      if (mounted && token == generation) {
        setState(() {
          error = '$e';
          repo = null;
        });
      }
    } finally {
      if (mounted && token == generation) setState(() => busy = false);
    }
  }

  Future<void> openActions() async {
    final current = repo;
    if (current == null || busy) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => WorkspaceDialog(current),
    );
    if (!mounted) return;
    path.text = current.path;
    await load(branch);
  }

  void select(Commit? c) => setState(() {
    showDetail = true;
    selected = c;
    diff = repo!.patch(c);
  });
  Widget nav(String title, IconData icon, bool active, VoidCallback tap) =>
      ListTile(
        dense: true,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        selected: active,
        selectedTileColor: mint.withAlpha(22),
        selectedColor: mint,
        leading: Icon(icon, size: 18),
        title: Text(title, overflow: TextOverflow.ellipsis),
        onTap: () {
          if (navKey.currentState?.isDrawerOpen == true) {
            Navigator.of(context).pop();
          }
          tap();
        },
      );
  @override
  Widget build(BuildContext context) {
    final q = search.text.toLowerCase();
    final visible =
        commits.indexed.where((pair) {
          final c = pair.$2;
          return '${c.subject} ${c.author} ${c.id} ${c.refs}'
              .toLowerCase()
              .contains(q);
        }).toList();
    final size = MediaQuery.sizeOf(context);
    final wide = size.width >= 1024;
    final compact = size.width < 760;
    final single = compact || (!wide && size.height < 620);
    final history = Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(14),
          child: TextField(
            controller: search,
            focusNode: searchFocus,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              suffixIcon:
                  q.isEmpty
                      ? null
                      : IconButton(
                        tooltip: '清除搜索',
                        onPressed: () => setState(search.clear),
                        icon: const Icon(Icons.close),
                      ),
              prefixIcon: const Icon(Icons.search),
              hintText: '搜索提交、作者或哈希',
            ),
          ),
        ),
        Expanded(
          child:
              visible.isEmpty
                  ? Center(child: Text(q.isEmpty ? '暂无提交' : '没有匹配的提交'))
                  : ListView.builder(
                    itemCount: visible.length,
                    itemExtent: 72,
                    itemBuilder: (_, i) {
                      final (index, c) = visible[i];
                      final track = tracks[index];
                      return Material(
                        color: selected == c ? mint.withAlpha(25) : bg,
                        child: InkWell(
                          onTap: () => select(c),
                          child: Row(
                            children: [
                              if (q.isEmpty)
                                SizedBox(
                                  width: 80,
                                  height: 72,
                                  child: CustomPaint(
                                    painter: Graph(track, tracks),
                                  ),
                                )
                              else
                                const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      c.subject,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text.rich(
                                      TextSpan(
                                        children: [
                                          TextSpan(
                                            text: '${c.id.substring(0, 7)}   ',
                                            style: const TextStyle(color: mint),
                                          ),
                                          TextSpan(
                                            text: '${c.author}   ${c.date}   ',
                                          ),
                                          TextSpan(
                                            text: c.refs,
                                            style: const TextStyle(
                                              color: Color(0xffb8a7ff),
                                            ),
                                          ),
                                        ],
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: muted,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 10),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
        ),
        Text(
          '显示 ${visible.length} 条 · 最多读取 300 条',
          style: const TextStyle(color: muted, fontSize: 12),
        ),
        const SizedBox(height: 8),
      ],
    );
    final detail = ColoredBox(
      color: panel,
      child: Column(
        children: [
          ListTile(
            leading:
                single
                    ? IconButton(
                      tooltip: '返回历史',
                      onPressed: () => setState(() => showDetail = false),
                      icon: const Icon(Icons.arrow_back),
                    )
                    : null,
            title: Text(
              selected == null ? '工作区变更' : '提交详情',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle:
                selected == null
                    ? null
                    : Text(
                      '${selected!.id.substring(0, 8)}   ${selected!.author}   ${selected!.date}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
            trailing:
                selected == null
                    ? null
                    : IconButton(
                      tooltip: '复制完整哈希',
                      icon: const Icon(Icons.copy, size: 18),
                      onPressed:
                          () => Clipboard.setData(
                            ClipboardData(text: selected!.id),
                          ),
                    ),
          ),
          const Divider(height: 1),
          Expanded(
            child: FutureBuilder<String>(
              future: diff,
              builder: (_, s) {
                if (s.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                final lines = (s.error?.toString() ?? s.data ?? '').split('\n');
                return SelectionArea(
                  child: ListView.builder(
                    key: ObjectKey(diff),
                    padding: const EdgeInsets.all(12),
                    itemCount: lines.length,
                    itemBuilder: (_, i) {
                      final l = lines[i];
                      final color =
                          l.startsWith('+')
                              ? mint
                              : l.startsWith('-')
                              ? const Color(0xffff919b)
                              : l.startsWith('@@')
                              ? colors[3]
                              : l.startsWith('diff --git')
                              ? colors[2]
                              : null;
                      return ColoredBox(
                        color: color?.withAlpha(14) ?? Colors.transparent,
                        child: Text(
                          l,
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 13,
                            height: 1.6,
                            color: color,
                          ),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
    final sidebar = Material(
      color: panel,
      child: ListView(
        padding: const EdgeInsets.all(10),
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(14, 14, 0, 10),
            child: Text('仓库', style: TextStyle(color: muted, fontSize: 12)),
          ),
          nav(
            '全部历史',
            Icons.history,
            branch == null && selected != null,
            () => load(),
          ),
          nav('工作区', Icons.edit_note, selected == null, () => select(null)),
          const Divider(height: 32),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 0, 10),
            child: Text(
              '本地分支   ${branches.length}',
              style: const TextStyle(color: muted, fontSize: 12),
            ),
          ),
          for (final b in branches)
            nav(
              b,
              Icons.fork_right,
              branch == b && selected != null,
              () => load(b),
            ),
        ],
      ),
    );
    final welcome = Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Column(
            children: [
              const CircleAvatar(
                radius: 36,
                backgroundColor: panel,
                child: Icon(Icons.account_tree_outlined, size: 34, color: mint),
              ),
              const SizedBox(height: 20),
              const Text(
                '打开本地仓库',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 10),
              const Text(
                '在上方输入仓库路径，按回车查看分支、提交和文件差异。',
                textAlign: TextAlign.center,
                style: TextStyle(color: muted),
              ),
              if (error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 20),
                  child: SelectableText(
                    error!,
                    style: const TextStyle(color: Color(0xffffa49c)),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    final mac = Theme.of(context).platform == TargetPlatform.macOS;
    return CallbackShortcuts(
      bindings: {
        SingleActivator(LogicalKeyboardKey.keyL, meta: mac, control: !mac): () {
          pathFocus.requestFocus();
          path.selection = TextSelection(
            baseOffset: 0,
            extentOffset: path.text.length,
          );
        },
        if (repo != null)
          SingleActivator(
            LogicalKeyboardKey.keyF,
            meta: mac,
            control: !mac,
          ): () {
            setState(() => showDetail = false);
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) searchFocus.requestFocus();
            });
          },
        const SingleActivator(LogicalKeyboardKey.f5): () => load(branch),
      },
      child: Scaffold(
        key: navKey,
        drawer: compact && repo != null ? Drawer(child: sidebar) : null,
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(10),
                child: Row(
                  children: [
                    if (compact && repo != null)
                      Builder(
                        builder:
                            (ctx) => IconButton(
                              tooltip: '仓库导航',
                              onPressed: () => Scaffold.of(ctx).openDrawer(),
                              icon: const Icon(Icons.menu),
                            ),
                      ),
                    if (!compact) ...[
                      const SizedBox(width: 10),
                      const Icon(Icons.account_tree, color: mint),
                      const SizedBox(width: 10),
                      const Text(
                        'Git View',
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(width: 32),
                    ],
                    Expanded(
                      child: TextField(
                        controller: path,
                        focusNode: pathFocus,
                        onSubmitted: (_) => load(),
                        decoration: const InputDecoration(
                          hintText: '输入本地仓库路径',
                          prefixIcon: Icon(Icons.folder_outlined),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: () => load(),
                      child: const Text('打开'),
                    ),
                    if (repo != null)
                      if (wide)
                        TextButton.icon(
                          onPressed: busy ? null : openActions,
                          icon: const Icon(Icons.sync),
                          label: const Text('提交与同步'),
                        )
                      else
                        IconButton(
                          tooltip: '提交与同步',
                          onPressed: busy ? null : openActions,
                          icon: const Icon(Icons.sync),
                        ),
                    IconButton(
                      tooltip: '刷新 (F5)',
                      onPressed: () => load(branch),
                      icon: const Icon(Icons.refresh),
                    ),
                  ],
                ),
              ),
              if (busy)
                const LinearProgressIndicator(minHeight: 1)
              else
                const Divider(height: 1),
              Expanded(
                child:
                    repo == null
                        ? welcome
                        : Row(
                          children: [
                            if (!compact) ...[
                              SizedBox(width: wide ? 210 : 184, child: sidebar),
                              const VerticalDivider(width: 1),
                            ],
                            Expanded(
                              child:
                                  single
                                      ? (showDetail ? detail : history)
                                      : Flex(
                                        direction:
                                            wide
                                                ? Axis.horizontal
                                                : Axis.vertical,
                                        children: [
                                          Expanded(flex: 6, child: history),
                                          Expanded(flex: 5, child: detail),
                                        ],
                                      ),
                            ),
                          ],
                        ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class Graph extends CustomPainter {
  final Track track;
  final List<Track> all;
  Graph(this.track, this.all);
  @override
  void paint(Canvas canvas, Size size) {
    final n = all
        .expand((t) => t.edges)
        .fold<int>(1, (v, e) => v > e.$2 ? v : e.$2);
    if (!identical(track, all.first)) {
      final prev = all[all.indexOf(track) - 1];
      if (prev.edges.any((e) => e.$2 == track.lane)) {
        canvas.drawLine(
          Offset(17 + track.lane * (48 / n).clamp(0, 15), 0),
          Offset(17 + track.lane * (48 / n).clamp(0, 15), 36),
          Paint()
            ..color = colors[track.lane % 4]
            ..strokeWidth = 2,
        );
      }
    }
    double x(int i) => 17 + i * (48 / n).clamp(0, 15);
    final pen =
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2;
    for (final (from, to) in track.edges) {
      pen.color = colors[(from == track.lane ? to : from) % colors.length];
      canvas.drawPath(
        Path()
          ..moveTo(x(from), 0)
          ..lineTo(x(from), 36)
          ..cubicTo(x(from), 55, x(to), 53, x(to), 72),
        pen,
      );
    }
    final center = Offset(x(track.lane), 36);
    canvas.drawCircle(center, 6, Paint()..color = colors[track.lane % 4]);
    canvas.drawCircle(center, 3, Paint()..color = bg);
  }

  @override
  bool shouldRepaint(Graph old) => old.track != track;
}
