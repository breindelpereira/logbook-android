import 'package:material_ui/material_ui.dart';
import 'screens/home_screen.dart';
import 'state/logbook_controller.dart';
import 'theme/logbook_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const LogbookApp());
}

class LogbookApp extends StatefulWidget {
  const LogbookApp({super.key, this.controller});

  final LogbookController? controller;

  @override
  State<LogbookApp> createState() => _LogbookAppState();
}

class _LogbookAppState extends State<LogbookApp> {
  late final LogbookController _controller;
  late final bool _ownsController;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _controller = widget.controller ?? LogbookController();
    if (!_controller.isLoaded) {
      _controller.init();
    }
  }

  @override
  void dispose() {
    if (_ownsController) _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        return MaterialApp(
          title: 'Logbook',
          debugShowCheckedModeBanner: false,
          theme: LogbookTheme.light(),
          darkTheme: LogbookTheme.dark(),
          themeMode: _controller.themeMode,
          home: _controller.isLoaded
              ? HomeScreen(controller: _controller)
              : const Scaffold(
                  body: Center(child: CircularProgressIndicator()),
                ),
        );
      },
    );
  }
}
