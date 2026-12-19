import 'package:diacritic/diacritic.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/storage/local_store.dart';
import '../../core/theme/sidewave_theme.dart';
import '../profile/local_profile.dart';
import '../../core/widgets/record_art.dart';
import 'listening_preferences.dart';
import 'preparing_mix_screen.dart';
import '../podcasts/podcast_catalog.dart';
import '../podcasts/podcast_cover.dart';

enum _SetupPhase { picking, preparing, review }

class AccountSetupPage extends ConsumerStatefulWidget {
  const AccountSetupPage({super.key});

  @override
  ConsumerState<AccountSetupPage> createState() => _AccountSetupPageState();
}

class _AccountSetupPageState extends ConsumerState<AccountSetupPage> {
  final _search = TextEditingController();
  final _searchKey = GlobalKey();
  final _scroll = ScrollController();
  final _queries = <PreferenceKind, String>{};
  late final Set<String> _artists;
  late final Set<String> _podcasts;
  PreferenceKind _kind = PreferenceKind.artist;
  _SetupPhase _phase = _SetupPhase.picking;
  bool _includePodcasts = false;
  bool _skipped = false;

  @override
  void initState() {
    super.initState();
    final preferences = ref.read(listeningPreferencesProvider);
    _artists = {...preferences.artists};
    _podcasts = {...preferences.podcasts};
  }

  @override
  void dispose() {
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  bool get _choosingArtists => _kind == PreferenceKind.artist;
  bool get _reviewing => _phase == _SetupPhase.review;
  Set<String> get _selection => _choosingArtists ? _artists : _podcasts;
  int get _minimum =>
      _kind.minimum.clamp(0, ref.read(artistChoicesProvider).length);
  bool get _canContinue => _selection.length >= _minimum;

  void _choose(PreferenceKind kind) {
    FocusScope.of(context).unfocus();
    _queries[_kind] = _search.text;
    _search.text = _queries[kind] ?? '';
    setState(() {
      _kind = kind;
      _phase = _SetupPhase.picking;
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _review({bool includePodcasts = false, bool skipped = false}) {
    FocusScope.of(context).unfocus();
    final animate = !skipped && !MediaQuery.disableAnimationsOf(context);
    setState(() {
      _includePodcasts = includePodcasts;
      _skipped = skipped;
      _phase = animate ? _SetupPhase.preparing : _SetupPhase.review;
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  Future<void> _finish() async {
    final store = ref.read(localStoreProvider);
    ref
        .read(listeningPreferencesProvider.notifier)
        .save(
          _skipped ? const {} : _artists,
          _includePodcasts ? _podcasts : const {},
        );
    ref.read(localProfileProvider.notifier).update(onboarded: true);
    await store.flush();
    if (mounted) context.go('/home');
  }

  String _normalized(String text) =>
      removeDiacritics(text.trim().toLowerCase());

  @override
  Widget build(BuildContext context) {
    final artists = ref.watch(artistChoicesProvider);
    if (_phase == _SetupPhase.preparing) {
      // Keep a slot for a podcast even when more than three artists were picked.
      final artwork = [
        ...artists.where((pick) => _artists.contains(pick.name)).take(3),
        if (_includePodcasts)
          ...podcasts.where((pick) => _podcasts.contains(pick.name)).take(1),
      ];
      return PreparingMixScreen(
        picks: artwork,
        onComplete: () => setState(() => _phase = _SetupPhase.review),
      );
    }

    final prompt = _choosingArtists
        ? 'Search artists or genres'
        : 'Search podcasts or topics';
    final query = _normalized(_search.text);
    final entries = (_choosingArtists ? artists : podcasts)
        .where(
          (entry) =>
              _normalized('${entry.name} ${entry.category}').contains(query),
        )
        .toList();

    final picked = [
      ...artists.where((item) => _artists.contains(item.name)),
      if (_includePodcasts)
        ...podcasts.where((item) => _podcasts.contains(item.name)),
    ];
    if (_reviewing) {
      return Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!_skipped && picked.isNotEmpty)
                    PicksArtwork(picks: picked.take(5).toList())
                  else
                    const CircleAvatar(
                      radius: 35,
                      backgroundColor: SidewaveColors.green,
                      child: Icon(
                        Icons.check_rounded,
                        color: Colors.black,
                        size: 36,
                      ),
                    ),
                  const SizedBox(height: 26),
                  Text(
                    _skipped ? 'You’re all set.' : 'Your mix is ready',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 27,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -.8,
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (_skipped)
                    const Text(
                      'You can add listening preferences whenever you’re ready.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: SidewaveColors.muted),
                    )
                  else
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 7,
                      runSpacing: 4,
                      children: [
                        for (final pick in picked) Chip(label: Text(pick.name)),
                      ],
                    ),
                  const SizedBox(height: 36),
                  FilledButton(
                    onPressed: _finish,
                    style: _pill,
                    child: const Text('Go to Home'),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: () => _choose(PreferenceKind.artist),
                    child: const Text(
                      'Edit listening preferences',
                      style: TextStyle(color: SidewaveColors.green),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    final count = _selection.length;
    final label = _choosingArtists
        ? (count < _minimum
              ? '$count of $_minimum artists selected'
              : '$count artists selected')
        : '$count ${count == 1 ? 'podcast' : 'podcasts'} selected';
    final compact = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, bounds) {
            final keyboard = compact;
            final textScale = MediaQuery.textScalerOf(context).scale(14);
            final cols = textScale > 25
                ? 1
                : textScale > 18 || bounds.maxWidth < 315
                ? 2
                : 3;
            final small =
                bounds.maxHeight < 470 ||
                (textScale > 18 && bounds.maxHeight < 680) ||
                textScale >= 25;
            final header = Padding(
              padding: const EdgeInsets.fromLTRB(10, 2, 10, 0),
              child: Row(
                children: [
                  if (context.canPop() || !_choosingArtists)
                    BackButton(
                      onPressed: () => _choosingArtists
                          ? context.pop()
                          : _choose(PreferenceKind.artist),
                    ),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: _choosingArtists
                            ? () => _review(skipped: true)
                            : () => _choose(PreferenceKind.artist),
                        child: Text(
                          _choosingArtists ? 'Skip for now' : 'Back to artists',
                          style: const TextStyle(color: Colors.white),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
            final title = Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
              child: Text(
                _choosingArtists
                    ? 'Choose $_minimum or more artists you like.'
                    : 'Now choose some podcasts.',
                style: const TextStyle(
                  fontSize: 28,
                  letterSpacing: -1.1,
                  height: 1.08,
                  fontWeight: FontWeight.w800,
                ),
              ),
            );
            final search = Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Theme(
                data: Theme.of(context).copyWith(
                  textSelectionTheme: const TextSelectionThemeData(
                    cursorColor: Colors.black,
                    selectionColor: Color(0x443699ef),
                    selectionHandleColor: Colors.black,
                  ),
                ),
                child: TextField(
                  key: _searchKey,
                  controller: _search,
                  onSubmitted: (_) => FocusScope.of(context).unfocus(),
                  onChanged: (_) {
                    setState(() {});
                    if (_scroll.hasClients) _scroll.jumpTo(0);
                  },
                  textInputAction: TextInputAction.search,
                  style: const TextStyle(
                    color: Colors.black,
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                  ),
                  decoration: InputDecoration(
                    hintText: textScale > 18
                        ? (_choosingArtists ? 'Find artists' : 'Find shows')
                        : prompt,
                    hintStyle: const TextStyle(
                      color: Color(0xff505050),
                      fontSize: 15,
                    ),
                    fillColor: Colors.white,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    prefixIcon: const Icon(Icons.search, color: Colors.black),
                    enabledBorder: OutlineInputBorder(
                      borderSide: BorderSide.none,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderSide: BorderSide.none,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    suffixIcon: query.isEmpty
                        ? keyboard
                              ? IconButton(
                                  tooltip: 'Dismiss keyboard',
                                  onPressed: () =>
                                      FocusScope.of(context).unfocus(),
                                  icon: const Icon(
                                    Icons.keyboard_hide_outlined,
                                    color: Colors.black,
                                  ),
                                )
                              : null
                        : IconButton(
                            tooltip: 'Clear search',
                            onPressed: () => setState(_search.clear),
                            icon: const Icon(Icons.cancel, color: Colors.black),
                          ),
                  ),
                ),
              ),
            );
            final footer = Padding(
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 8),
              child: Column(
                children: [
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      label,
                      style: const TextStyle(
                        fontSize: 12,
                        color: SidewaveColors.muted,
                      ),
                    ),
                  ),
                  const SizedBox(height: 7),
                  FilledButton(
                    style: _pill,
                    onPressed: !_canContinue
                        ? null
                        : _choosingArtists
                        ? () => _choose(PreferenceKind.podcast)
                        : () => _review(includePodcasts: true),
                    child: Text(
                      _choosingArtists ? 'Choose podcasts' : 'Finish setup',
                    ),
                  ),
                  if (_canContinue)
                    TextButton(
                      onPressed: () => _review(),
                      child: Text(
                        _choosingArtists
                            ? 'Finish with artists'
                            : 'Skip podcasts',
                        style: const TextStyle(color: Colors.white),
                      ),
                    ),
                ],
              ),
            );
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!keyboard && !small) ...[header, title],
                if (!small || keyboard) search,
                Expanded(
                  child: ListView(
                    controller: _scroll,
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.only(bottom: 20),
                    children: [
                      if (small && !keyboard) ...[header, title, search],
                      Padding(
                        padding: const EdgeInsets.fromLTRB(15, 18, 15, 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (entries.isEmpty)
                              Column(
                                children: [
                                  const SizedBox(height: 28),
                                  const Icon(
                                    Icons.search_off_rounded,
                                    size: 48,
                                    color: SidewaveColors.muted,
                                  ),
                                  const SizedBox(height: 15),
                                  const Text(
                                    'No matches. Try another search.',
                                    textAlign: TextAlign.center,
                                  ),
                                  TextButton(
                                    onPressed: () => setState(_search.clear),
                                    child: const Text('Clear search'),
                                  ),
                                ],
                              )
                            else
                              LayoutBuilder(
                                builder: (context, box) {
                                  final width =
                                      (box.maxWidth - (cols - 1) * 14) / cols;
                                  return Wrap(
                                    spacing: 13.9,
                                    runSpacing: 22,
                                    children: [
                                      for (final entry in entries)
                                        SizedBox(
                                          width: width,
                                          child: _PreferenceTile(
                                            preference: entry,
                                            artist: _choosingArtists,
                                            selected: _selection.contains(
                                              entry.name,
                                            ),
                                            onTap: () => setState(() {
                                              if (!_selection.remove(
                                                entry.name,
                                              )) {
                                                _selection.add(entry.name);
                                              }
                                            }),
                                          ),
                                        ),
                                    ],
                                  );
                                },
                              ),
                          ],
                        ),
                      ),
                      if (small && !keyboard) footer,
                    ],
                  ),
                ),
                if (!small && !keyboard) footer,
              ],
            );
          },
        ),
      ),
    );
  }
}

final _pill = FilledButton.styleFrom(
  backgroundColor: Colors.white,
  foregroundColor: Colors.black,
  minimumSize: const Size(128, 48),
  padding: const EdgeInsets.symmetric(horizontal: 27, vertical: 12),
  shape: const StadiumBorder(),
);

class _PreferenceTile extends StatelessWidget {
  const _PreferenceTile({
    required this.preference,
    required this.artist,
    required this.selected,
    required this.onTap,
  });
  final Preference preference;
  final bool artist, selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final show = artist
        ? null
        : podcastCatalog.firstWhere((s) => s.name == preference.name);
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Column(
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 146),
              child: AspectRatio(
                aspectRatio: 1,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    AnimatedScale(
                      scale: selected ? 0.94 : 1,
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : const Duration(milliseconds: 150),
                      child: show == null
                          ? RecordArt(
                              artist: preference.name,
                              color: preference.color,
                              initials: preference.initials,
                              radius: 140,
                            )
                          : PodcastCover(show: show),
                    ),
                    if (selected)
                      const Positioned(
                        right: 0,
                        top: 0,
                        child: CircleAvatar(
                          radius: 15,
                          backgroundColor: Colors.white,
                          child: Icon(
                            Icons.check_rounded,
                            color: Colors.black,
                            size: 22,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              preference.name,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                letterSpacing: -.23,
                fontWeight: FontWeight.w700,
                height: 1.17,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
