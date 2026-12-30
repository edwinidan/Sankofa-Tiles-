import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'features/reminders/reminder_lifecycle.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'core/utils/haptic_service.dart';
import 'providers/settings_provider.dart';
import 'providers/game_provider.dart';
import 'widgets/menu/menu_motion.dart';
import 'features/entry_flow/entry_flow_director.dart';
import 'features/entry_flow/age_survey.dart';
import 'providers/admob_provider.dart';

class SankofaTilesApp extends ConsumerStatefulWidget {
  const SankofaTilesApp({super.key});

  @override
  ConsumerState<SankofaTilesApp> createState() => _SankofaTilesAppState();
}

class _SankofaTilesAppState extends ConsumerState<SankofaTilesApp> {
  late final GoRouter _router;

  @override
  void initState() {
    super.initState();
    final storage = ref.read(storageServiceProvider);
    _router = createAppRouter(storage);
  }

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final storage = ref.watch(storageServiceProvider);
    final skin = ref.watch(settingsProvider.select((s) => s.skin));
    return MaterialApp.router(
      title: 'Adinkra Tiles',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme(skin),
      themeAnimationDuration: Duration.zero,
      routerConfig: _router,
      builder: (context, child) => ReminderLifecycle(
        router: _router,
        child: EntryFlowDirector(
          storage: storage,
          onReady: () async {
            if (storage.ageResponse == null) {
              final overlay =
                  _router.routerDelegate.navigatorKey.currentState!.overlay!;
              await showAgeSurvey(overlay.context, storage);
            }
            if (mounted) {
              ref
                  .read(adMobServiceProvider)
                  .applySurveyPolicy(restricted: storage.restricted);
            }
          },
          child: NotificationListener<GameMenuTap>(
            onNotification: (_) {
              HapticService.selectionClick(ref.read(settingsProvider).hapticIntensity);
              ref.read(audioServiceProvider).playMenuTap();
              return true;
            },
            child: child ?? const SizedBox.shrink(),
          ),
        ),
      ),
    );
  }
}
