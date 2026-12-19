import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'dart:async';

import 'features/community/notifications.dart';
import 'features/subscriptions/membership.dart';
import 'features/player/system_media.dart';
import 'features/catalog/music_catalog.dart';
import 'features/account/api.dart';
import 'features/account/account.dart';
import 'core/navigation/router.dart';
import 'core/storage/local_store.dart';
import 'core/theme/sidewave_theme.dart';
import 'features/listening/listening_pages.dart';
import 'features/profile/local_profile.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final media = await SystemMedia.initialize();
  runApp(_SidewaveBootstrap(media));
}

class _SidewaveBootstrap extends StatefulWidget {
  const _SidewaveBootstrap(this.media);
  final SystemMedia? media;

  @override
  State<_SidewaveBootstrap> createState() => _SidewaveBootstrapState();
}

class _SidewaveBootstrapState extends State<_SidewaveBootstrap> {
  MusicCatalog music = MusicCatalog.bundled;
  late final Future<AccountController> startup = initialize();
  AccountController? controller;
  Future<AccountController> initialize() async {
    final preferences = await SharedPreferences.getInstance();
    final account = AccountController(AccountApi(), LocalStore(preferences));
    await Future.wait([
      account.restore(),
      MusicCatalog.load().then<void>((value) => music = value),
    ]);
    controller = account;
    return account;
  }

  @override
  void dispose() {
    controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<AccountController>(
    future: startup,
    builder: (context, snapshot) {
      if (snapshot.hasError) return const ProviderScope(child: SidewaveApp());
      final account = snapshot.data;
      if (account == null) return const SplashView();
      return ValueListenableBuilder<int>(
        valueListenable: account.generation,
        builder: (context, version, _) => ProviderScope(
          key: ValueKey(version),
          overrides: [
            systemMediaProvider.overrideWithValue(widget.media),
            musicProvider.overrideWithValue(music),
            accountProvider.overrideWithValue(account),
            localStoreProvider.overrideWithValue(account.store),
          ],
          child: const SidewaveApp(),
        ),
      );
    },
  );
}

class SidewaveApp extends ConsumerStatefulWidget {
  const SidewaveApp({super.key});

  @override
  ConsumerState<SidewaveApp> createState() => _SidewaveAppState();
}

class _SidewaveAppState extends ConsumerState<SidewaveApp> {
  @override
  void initState() {
    super.initState();
    final account = ref.read(accountProvider);
    if (account != null && CommunityPush.supported && account.signedIn) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          unawaited(
            CommunityPush.initialize(account, () {
              if (mounted &&
                  account.signedIn &&
                  _router.state.uri.path != '/community/notifications') {
                _router.push('/community/notifications');
              }
            }),
          );
        }
      });
    }
    final membership = ref.read(membershipProvider);
    if (membership != null && membership.store.supported) {
      unawaited(membership.refresh(sync: true));
    }
  }

  late final _router = createSidewaveRouter(
    initial: ref.read(accountProvider)?.nextRoute,
    signedIn: ref.read(accountProvider)?.signedIn ?? false,
    hasCompletedSetup: () => ref.read(localProfileProvider).onboarded,
  );

  @override
  void dispose() {
    if (CommunityPush.supported) {
      CommunityPush.channel.setMethodCallHandler(null);
    }
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = ref.watch(
      localProfileProvider.select((profile) => profile.reduceMotion),
    );
    return MaterialApp.router(
      title: 'Sidewave',
      debugShowCheckedModeBanner: false,
      theme: sidewaveTheme(),
      routerConfig: _router,
      builder: (context, child) => LayoutBuilder(
        builder: (context, constraints) {
          final media = MediaQuery.of(context);
          final app = MediaQuery(
            data: media.copyWith(
              disableAnimations: media.disableAnimations || reduceMotion,
            ),
            child: child!,
          );
          if (constraints.maxWidth < 600) return app;
          return DecoratedBox(
            decoration: const BoxDecoration(
              gradient: RadialGradient(
                center: Alignment(0, -.42),
                radius: .85,
                colors: [Color(0xFF483253), Color(0xFF191320)],
              ),
            ),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: 460,
                    maxHeight: 940,
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(25),
                    child: app,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
