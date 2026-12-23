import 'package:material_ui/material_ui.dart';
import 'screens/home_shell.dart';
import 'screens/onboarding_screen.dart';
import 'services/app_state.dart';
import 'services/background_sync_service.dart';
import 'services/notification_service.dart';
import 'services/push_messaging_service.dart';
import 'theme/app_theme.dart';
import 'widgets/app_logo.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await NotificationService.instance.initialize();
  await BackgroundSyncService.instance.initializeAndRegister();
  final appState = AppState();
  runApp(EkoTarnowoApp(appState: appState));

  // Load state & fetch latest schedule while the animated splash screen is shown
  await appState.load();
  await PushMessagingService.instance.initialize(
    onAnnouncementReceived: () async {
      await appState.checkForScheduleUpdates(silent: true);
    },
  );
}

class EkoTarnowoApp extends StatefulWidget {
  const EkoTarnowoApp({super.key, required this.appState});

  final AppState appState;

  @override
  State<EkoTarnowoApp> createState() => _EkoTarnowoAppState();
}

class _EkoTarnowoAppState extends State<EkoTarnowoApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      widget.appState.onAppResumed();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.appState,
      builder: (context, _) {
        final Widget screen = !widget.appState.loaded
            ? const _SplashScreen(key: ValueKey('splash'))
            : widget.appState.onboardingCompleted
                ? HomeShell(
                    key: const ValueKey('home'),
                    appState: widget.appState,
                  )
                : OnboardingScreen(
                    key: const ValueKey('onboarding'),
                    appState: widget.appState,
                  );

        return MaterialApp(
          title: 'EkoTarnowo',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          themeMode: widget.appState.themeMode,
          home: AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            child: screen,
          ),
        );
      },
    );
  }
}

class _SplashScreen extends StatefulWidget {
  const _SplashScreen({super.key});

  @override
  State<_SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<_SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
    _scale = Tween<double>(begin: 0.94, end: 1.04).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ScaleTransition(
                scale: _scale,
                child: const AppLogo(size: 92),
              ),
              const SizedBox(height: 20),
              const Text(
                'EkoTarnowo',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Gmina Tarnowo Podgórne',
                style: TextStyle(
                  fontSize: 13.5,
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 28),
              SizedBox(
                width: 26,
                height: 26,
                child: CircularProgressIndicator(
                  strokeWidth: 2.8,
                  color: scheme.primary,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Pobieranie aktualnego harmonogramu...',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12.5,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
