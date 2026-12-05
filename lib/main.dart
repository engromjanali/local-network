import 'package:material_ui/material_ui.dart';

import 'app/app_services.dart';
import 'features/proof/proof_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final services = await AppServices.load();
  runApp(LanShareApp(services: services));
}

class LanShareApp extends StatelessWidget {
  const LanShareApp({super.key, required this.services});

  final AppServices services;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'LanShare',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: Colors.teal, useMaterial3: true),
      darkTheme: ThemeData(
        colorSchemeSeed: Colors.teal,
        brightness: Brightness.dark,
        useMaterial3: true,
      ),
      home: ProofScreen(services: services),
    );
  }
}
