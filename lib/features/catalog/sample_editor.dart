import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/sidewave_theme.dart';
import '../../core/widgets/record_art.dart';
import 'catalog.dart';

class SampleEditor extends StatefulWidget {
  const SampleEditor({
    super.key,
    required this.original,
    required this.defaultOrder,
    this.playlistName,
    this.nameLimit,
    this.currentId,
    required this.onSave,
    required this.onClose,
  }) : assert(playlistName == null || nameLimit != null);

  final List<Release> original;
  final List<Release> defaultOrder;
  final String? playlistName;
  final int? nameLimit;
  final String? currentId;
  final void Function(String name, List<Release> samples) onSave;
  final VoidCallback onClose;
  @override
  State<SampleEditor> createState() => _SampleEditorState();
}

class _SampleEditorState extends State<SampleEditor> {
  late final _title = TextEditingController(text: widget.playlistName);
  late var _draft = [...widget.original];
  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  void _move(int from, int to) {
    if (from != to) setState(() => _draft.insert(to, _draft.removeAt(from)));
  }

  @override
  Widget build(BuildContext context) {
    final changed =
        !listEquals(widget.original, _draft) ||
        _title.text.trim() != (widget.playlistName ?? '');
    final isPlaylist = widget.playlistName != null;
    final valid =
        !isPlaylist ||
        (_title.text.trim().isNotEmpty &&
            _title.text.trim().length <= widget.nameLimit!);
    final canReset =
        !listEquals(widget.defaultOrder, _draft) ||
        _title.text != (widget.playlistName ?? '');
    return Scaffold(
      appBar: AppBar(
        leading: BackButton(onPressed: widget.onClose),
        title: Text(isPlaylist ? 'Edit playlist' : 'Edit queue'),
        scrolledUnderElevation: 0,
        actions: [
          TextButton(
            onPressed: !canReset
                ? null
                : () => setState(() {
                    _draft = [...widget.defaultOrder];
                    _title.text = widget.playlistName ?? '';
                  }),
            child: const Text('Reset'),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: ReorderableListView.builder(
                    buildDefaultDragHandles: false,
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                    header: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (isPlaylist)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 16),
                            child: TextField(
                              controller: _title,
                              onChanged: (_) => setState(() {}),
                              textInputAction: TextInputAction.done,
                              decoration: InputDecoration(
                                labelText: 'Playlist name',
                                errorText: valid
                                    ? null
                                    : _title.text.trim().isEmpty
                                    ? 'Enter a playlist name.'
                                    : 'Use ${widget.nameLimit} characters or fewer.',
                              ),
                            ),
                          ),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Text(
                            _draft.isEmpty
                                ? 'No samples in this playlist.'
                                : _draft.length == 1
                                ? '1 sample'
                                : 'Drag a sample or use the arrows to move it.',
                            style: const TextStyle(color: SidewaveColors.muted),
                          ),
                        ),
                      ],
                    ),
                    itemCount: _draft.length,
                    onReorderItem: _move,
                    itemBuilder: (context, index) {
                      final release = _draft[index];
                      final current = release.id == widget.currentId;
                      return Material(
                        key: ValueKey(release.id),
                        color: current
                            ? SidewaveColors.panel
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(12),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: 7,
                            horizontal: 2,
                          ),
                          child: Row(
                            children: [
                              if (isPlaylist)
                                IconButton(
                                  tooltip: 'Remove ${release.title}',
                                  onPressed: () =>
                                      setState(() => _draft.removeAt(index)),
                                  icon: const Icon(
                                    Icons.remove_circle_outline_rounded,
                                    color: Color(0xfff0afcb),
                                    size: 22,
                                  ),
                                ),
                              if (!isPlaylist ||
                                  MediaQuery.sizeOf(context).width >= 390)
                                SizedBox.square(
                                  dimension: 40,
                                  child: RecordArt(
                                    track: release.id,
                                    color: release.color,
                                    radius: 8,
                                  ),
                                ),
                              const SizedBox(width: 9),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      release.title,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    Text(
                                      current
                                          ? '${release.artist} · Current sample'
                                          : release.artist,
                                      style: const TextStyle(
                                        color: SidewaveColors.muted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (_draft.length > 1)
                                IconButton(
                                  tooltip: 'Move ${release.title} up',
                                  onPressed: index > 0
                                      ? () => _move(index, index - 1)
                                      : null,
                                  icon: const Icon(
                                    Icons.keyboard_arrow_up_rounded,
                                  ),
                                ),
                              if (_draft.length > 1)
                                IconButton(
                                  tooltip: 'Move ${release.title} down',
                                  onPressed: index + 1 < _draft.length
                                      ? () => _move(index, index + 1)
                                      : null,
                                  icon: const Icon(
                                    Icons.keyboard_arrow_down_rounded,
                                  ),
                                ),
                              if (_draft.length > 1)
                                ReorderableDragStartListener(
                                  index: index,
                                  child: const SizedBox.square(
                                    dimension: 44,
                                    child: Icon(
                                      Icons.drag_handle_rounded,
                                      color: SidewaveColors.muted,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 5, 20, 16),
                  child: FilledButton(
                    onPressed: changed && valid
                        ? () => widget.onSave(_title.text.trim(), _draft)
                        : null,
                    child: Text(isPlaylist ? 'Save changes' : 'Save order'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
