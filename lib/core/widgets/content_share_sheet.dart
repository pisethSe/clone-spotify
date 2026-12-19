import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/sidewave_theme.dart';

Future<void> showContentShareSheet(
  BuildContext context, {
  required String heading,
  required String title,
  required String subtitle,
  required Widget artwork,
  required Color accent,
  required String details,
  required String linkRoute,
  String? caption,
}) => showModalBottomSheet<void>(
  context: context,
  useRootNavigator: true,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  constraints: const BoxConstraints(maxWidth: 460),
  builder: (context) => _ContentShareSheet(
    heading: heading,
    title: title,
    subtitle: subtitle,
    artwork: artwork,
    accent: accent,
    details: details,
    linkRoute: linkRoute,
    caption: caption,
  ),
);

class _ContentShareSheet extends StatefulWidget {
  const _ContentShareSheet({
    required this.heading,
    required this.title,
    required this.subtitle,
    required this.artwork,
    required this.accent,
    required this.details,
    required this.linkRoute,
    this.caption,
  });

  final String heading;
  final String title;
  final String subtitle;
  final Widget artwork;
  final Color accent;
  final String details;
  final String linkRoute;
  final String? caption;

  @override
  State<_ContentShareSheet> createState() => _ContentShareSheetState();
}

class _ContentShareSheetState extends State<_ContentShareSheet> {
  var _copying = false;
  String? _status;
  String? _manualCopy;

  Future<void> _copy(String value, String success) async {
    setState(() {
      _copying = true;
      _status = null;
      _manualCopy = null;
    });
    var copied = false;
    try {
      await Clipboard.setData(ClipboardData(text: value));
      copied = true;
    } catch (_) {
      // Keep the content selectable if clipboard access is unavailable.
    }
    if (!mounted) return;
    setState(() {
      _copying = false;
      _status = copied ? success : 'Select the text below to copy it.';
      _manualCopy = copied ? null : value;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final details = widget.details;
    final base = Uri.base;
    final link = kIsWeb
        ? Uri(
            scheme: base.scheme,
            host: base.host,
            port: base.hasPort ? base.port : null,
            path: base.path,
            fragment: widget.linkRoute,
          ).toString()
        : null;

    return SafeArea(
      top: false,
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        children: [
          Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    widget.heading,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Close share sheet',
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 17),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
                colors: [
                  Color.lerp(SidewaveColors.ink, widget.accent, .30)!,
                  SidewaveColors.panel,
                ],
              ),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              children: [
                SizedBox.square(dimension: 140, child: widget.artwork),
                const SizedBox(height: 14),
                Text(
                  widget.title,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  widget.subtitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: SidewaveColors.muted),
                ),
                if (widget.caption case final caption?) ...[
                  const SizedBox(height: 4),
                  Text(
                    caption,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: SidewaveColors.muted,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (link != null) ...[
            FilledButton.icon(
              onPressed: _copying ? null : () => _copy(link, 'Link copied'),
              icon: const Icon(Icons.link_rounded, size: 20),
              label: const Text('Copy link'),
            ),
            const SizedBox(height: 4),
            OutlinedButton.icon(
              onPressed: _copying
                  ? null
                  : () => _copy(details, 'Details copied'),
              icon: const Icon(Icons.copy_rounded, size: 18),
              label: const Text('Copy details'),
            ),
          ] else
            FilledButton.icon(
              onPressed: _copying
                  ? null
                  : () => _copy(details, 'Details copied'),
              icon: const Icon(Icons.copy_rounded, size: 18),
              label: const Text('Copy details'),
            ),
          if (_status case final status?)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  status,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: SidewaveColors.highlight),
                ),
              ),
            ),
          if (_manualCopy case final text?)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: SelectableText(text, textAlign: TextAlign.center),
            ),
        ],
      ),
    );
  }
}
