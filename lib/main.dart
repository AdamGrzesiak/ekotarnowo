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
  await appState.load();
  await PushMessagingService.instance.initialize(
    onAnnouncementReceived: () async {
      await appState.checkForScheduleUpdates(silent: true);
    },
  );
  runApp(EkoTarnowoApp(appState: appState));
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
        return MaterialApp(
          title: 'EkoTarnowo',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          themeMode: widget.appState.themeMode,
          home: !widget.appState.loaded
              ? const _SplashScreen()
              : widget.appState.onboardingCompleted
                  ? HomeShell(appState: widget.appState)
                  : OnboardingScreen(appState: widget.appState),
        );
      },
    );
  }
}

class _SplashScreen extends StatelessWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppLogo(size: 88),
            SizedBox(height: 18),
            Text(
              'EkoTarnowo',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
            ),
          ],
        ),
      ),
    );
  }
}
