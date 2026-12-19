import 'dart:async';

import '../spoken/player.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:just_audio/just_audio.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/feature_page.dart';
import '../account/api.dart';
import '../catalog/catalog.dart';
import '../player/preview_player.dart';
import '../player/player_preferences.dart';
import '../player/audio_output.dart';
import 'downloads.dart';
import 'storage_native.dart'
    if (dart.library.js_interop) 'storage_web.dart'
    as files;

class DownloadPage extends ConsumerStatefulWidget {
  const DownloadPage(this.view, {super.key});
  final String view;
  @override
  ConsumerState<DownloadPage> createState() => _DownloadPageState();
}

class _DownloadPageState extends ConsumerState<DownloadPage>
    with WidgetsBindingObserver {
  late final d = ref.read(downloadsProvider);
  int filter = 0;
  String? playing, source;
  AudioPlayer? audio;
  Timer? timer;
  bool loading = false;
  final scroll = ScrollController();
  bool get devices => widget.view == 'devices';
  bool get offline => widget.view == 'offline';
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    d.addListener(guard);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) d.refresh();
    });
    timer = Timer.periodic(const Duration(seconds: 2), (_) {
      guard();
      if (d.cache.values.any(
        (g) => DateTime.parse(g['expires']).isBefore(DateTime.now()),
      )) {
        setState(() {});
      }
    });
  }

  void guard() {
    if (playing != null && !d.valid(playing!)) stop();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      guard();
      d.refresh();
    } else {
      stop();
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    d.removeListener(guard);
    WidgetsBinding.instance.removeObserver(this);
    release();
    scroll.dispose();
    super.dispose();
  }

  void release() {
    final p = audio, uri = source;
    audio = null;
    source = null;
    if (p != null) unawaited(p.dispose());
    if (uri != null) files.releaseAudio(uri);
  }

  void stop() {
    release();
    if (mounted) {
      setState(() {
        playing = null;
        loading = false;
      });
    }
  }

  Future<void> toggle(Release item) async {
    if (playing == item.id) {
      stop();
      return;
    }
    if (loading) return;
    stop();
    final p = AudioPlayer();
    audio = p;
    setState(() {
      loading = true;
      playing = item.id;
    });
    try {
      await ref.read(voiceProvider.notifier).pause();
      if (!mounted) return;
      await ref.read(previewPlayerProvider.notifier).pause();
      final uri = await d.source(item.id);
      if (!mounted || p != audio) {
        if (uri != null) files.releaseAudio(uri);
        return;
      }
      if (uri == null || !d.valid(item.id)) {
        stop();
        return;
      }
      source = uri;
      await p.setUrl(uri);
      if (!mounted || p != audio) return;
      setState(() => loading = false);
      await p.play();
    } catch (_) {
      if (mounted && p == audio) {
        notice(context, 'Could not play this file. Download it again.');
      }
    } finally {
      if (mounted && p == audio) stop();
    }
  }

  void open(String page) {
    stop();
    context.push('/$page');
  }

  void top() {
    if (mounted && scroll.hasClients) {
      scroll.animateTo(
        0,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOut,
      );
    }
  }

  Future<void> deviceOptions(Json item) async {
    final choice = await choose(
      context,
      item['label'],
      ['Rename device', 'Remove device'],
      icons: [Icons.edit_outlined, Icons.delete_outline],
    );
    if (choice == null || !mounted) return;
    final id = item['id'];
    if (choice == 1) {
      if (await choose(context, 'Remove this device and its downloads?', [
                'Remove device',
                'Cancel',
              ]) ==
              0 &&
          mounted) {
        await d.change('remove', {'id': id});
      }
    } else {
      var name = item['label'] as String;
      final next = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Rename device'),
          content: TextFormField(
            initialValue: name,
            autofocus: true,
            maxLength: 40,
            onChanged: (v) => name = v,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, name.trim()),
              child: const Text('Save'),
            ),
          ],
        ),
      );
      if (next != null && next.isNotEmpty && mounted) {
        await d.change('rename', {'id': id, 'label': next});
      }
    }
    top();
  }

  Future<void> options(Release item) async {
    final choice = await choose(context, item.title, [
      if (d.authenticated) 'Renew download',
      'Remove download',
    ]);
    if (choice == null || !mounted) return;
    if (playing == item.id) stop();
    if (choice == 0 && d.authenticated) {
      await d.download(item);
    } else {
      await d.remove(item.id);
    }
    if (d.message != null) top();
  }

  Widget row(Release item) {
    final i = catalog.indexOf(item),
        on = playing == item.id,
        info = d.cache[item.id];
    final ready = d.valid(item.id), pending = d.downloading == item.id;
    final title = item.title;
    final detail = info == null
        ? item.artist
        : !ready
        ? 'Expired · Renew online'
        : 'Until ${MaterialLocalizations.of(context).formatMediumDate(DateTime.parse(info['expires']).toLocal())}';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          SizedBox.square(dimension: 46, child: sleeve(i, 46)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                label(title, color: on ? accent : null),
                space(3),
                caption(pending ? 'Saving…' : detail),
                if (on || pending) ...[
                  space(5),
                  if (pending)
                    LinearProgressIndicator(value: d.progress)
                  else
                    StreamBuilder<Duration>(
                      stream: audio?.positionStream,
                      builder: (_, snapshot) => LinearProgressIndicator(
                        value:
                            ((snapshot.data?.inMilliseconds ?? 0) /
                                    (audio?.duration?.inMilliseconds ?? 1))
                                .clamp(0, 1),
                      ),
                    ),
                ],
              ],
            ),
          ),
          if (pending || on && loading)
            const SizedBox.square(
              dimension: 30,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          else if (ready)
            action(
              on ? 'Stop $title' : 'Play $title offline',
              on ? Icons.stop_circle_outlined : Icons.play_circle_outline,
              () => toggle(item),
            )
          else if (info == null && d.authenticated)
            IconButton(
              tooltip: 'Download $title',
              onPressed: d.busy
                  ? null
                  : () async {
                      await d.download(item);
                      if (d.message != null) top();
                    },
              icon: const Icon(Icons.download_rounded),
            ),
          if (info != null)
            action('Options for $title', Icons.more_horiz, () {
              if (!d.busy) options(item);
            }),
        ],
      ),
    );
  }

  List<Widget> get library {
    final list = catalog
        .where(
          (t) => offline || filter == 1
              ? d.cache.containsKey(t.id)
              : filter == 2
              ? !d.valid(t.id)
              : true,
        )
        .toList();
    final count = d.cache.keys.where(d.valid).length;
    return [
      Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xff694989), Color(0xff38244d)],
          ),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  offline ? Icons.wifi_off : Icons.offline_pin_outlined,
                  color: accent,
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: label(
                    offline ? 'On this device' : 'Offline listening',
                    size: 20,
                  ),
                ),
              ],
            ),
            space(14),
            label(
              '$count of ${catalog.length} saved · ${(d.size / 1024).ceil()} KB',
              size: 15,
            ),
            space(10),
            LinearProgressIndicator(
              value: count / catalog.length,
              borderRadius: BorderRadius.circular(5),
              backgroundColor: tonal,
              minHeight: 6,
            ),
            space(12),
            label(
              'Saved previews play for seven days without a connection.',
              weight: FontWeight.w400,
              size: 14,
            ),
          ],
        ),
      ),
      if (!offline) ...[
        featureRow(
          'Saved music',
          detail: 'Listen without streaming',
          art: badge(Icons.wifi_off),
          tap: () => open('offline'),
        ),
        pills(
          ['All', 'Saved', 'Available'],
          filter,
          (index) => setState(() => filter = index),
        ),
        space(10),
      ] else
        space(14),
      if (list.isEmpty) ...[
        space(20),
        caption('No previews here yet.', center: true),
        space(20),
      ],
      for (final item in list) row(item),
      if (offline) ...[
        space(16),
        primary(
          d.authenticated ? 'Manage downloads' : 'Return to Sidewave',
          () => back(context, d.authenticated ? '/downloads' : '/'),
          secondary: true,
        ),
      ],
      if (!offline)
        featureRow(
          'Listening devices',
          art: badge(Icons.devices),
          tap: () => open('devices'),
        ),
    ];
  }

  List<Widget> get deviceList => [
    if (nativeIOS) ...[const AudioOutput(), space(18)],
    featureRow(
      'Listen together',
      detail: 'Start or join a live session',
      art: badge(Icons.groups_outlined),
      tap: () => open('session'),
    ),
    space(20),
    label('This device', size: 22),
    space(8),
    if (d.current == null) ...[
      caption('Register this device to save music and choose download alerts.'),
      space(16),
      primary('Register device', d.busy ? null : () => d.change('register')),
    ] else ...[
      deviceRow(d.current!),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: label('Download alerts'),
        subtitle: caption('Notify me when a track is saved.'),
        value: d.alerts,
        onChanged: d.busy ? null : (v) => d.change('alerts', {'enabled': v}),
      ),
    ],
    featureRow(
      'Downloads',
      art: badge(Icons.download_outlined),
      tap: () => open('downloads'),
    ),
    space(20),
    label('Other devices', size: 21),
    space(10),
    if (d.devices.where((item) => item['id'] != d.device).isEmpty)
      caption('No other devices registered.'),
    for (final item in d.devices)
      if (item['id'] != d.device) deviceRow(item),
    space(22),
    caption(
      'A removed device loses its saved music when it reconnects or its downloads expire.',
    ),
  ];
  Widget deviceRow(Json item) {
    final count = d.grants.where((g) => g['device'] == item['id']).length;
    return featureRow(
      item['label'],
      detail: '$count active download${count == 1 ? '' : 's'}',
      art: badge(Icons.devices_outlined),
      end: action('Manage ${item['label']}', Icons.more_horiz, () {
        if (!d.busy) deviceOptions(item);
      }),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: d,
    builder: (_, _) => FeaturePage(
      devices
          ? 'Listening devices'
          : offline
          ? 'Saved music'
          : 'Downloads',
      [
        if (d.busy) ...[const LinearProgressIndicator(minHeight: 2), space(10)],
        if (d.message != null) ...[
          Semantics(
            liveRegion: true,
            child: label(d.message!, size: 14, color: accent),
          ),
          space(14),
        ],
        ...devices ? deviceList : library,
      ],
      controller: scroll,
      tint: const Color(0xff412856),
      trailing: devices || offline
          ? action('Check downloads', Icons.refresh, () => d.refresh())
          : action(
              'Download settings',
              Icons.settings_outlined,
              () => open('devices'),
            ),
    ),
  );
}
