import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../features/connection/receive_cubit.dart';
import '../features/hosting/host_cubit.dart';
import '../features/onboarding/onboarding_screen.dart';
import '../features/settings/settings_cubit.dart';
import '../features/transfer/transfers_cubit.dart';
import '../l10n/l10n.dart';
import 'app_services.dart';
import 'home_screen.dart';

/// App root: app-wide cubits sit above the navigator so every pushed screen
/// can use them.
class LanShareApp extends StatelessWidget {
  const LanShareApp({super.key, required this.services});

  final AppServices services;

  static ThemeData theme(Brightness brightness) => ThemeData(
    colorSchemeSeed: Colors.teal,
    brightness: brightness,
    useMaterial3: true,
  );

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider.value(value: services.settings),
        BlocProvider(create: (_) => HostCubit(services)),
        BlocProvider(create: (_) => ReceiveCubit(services)),
        BlocProvider(create: (_) => TransfersCubit(services.transfers)),
      ],
      child: BlocBuilder<SettingsCubit, Settings>(
        buildWhen: (a, b) => a.language != b.language,
        builder: (context, settings) => MaterialApp(
          onGenerateTitle: (context) => context.l10n.appTitle,
          debugShowCheckedModeBanner: false,
          theme: theme(Brightness.light),
          darkTheme: theme(Brightness.dark),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: switch (settings.language) {
            final code? => Locale(code),
            null => null,
          },
          home: BlocBuilder<SettingsCubit, Settings>(
            buildWhen: (a, b) => a.onboarded != b.onboarded,
            builder: (context, s) => s.onboarded
                ? HomeScreen(services: services)
                : const OnboardingScreen(),
          ),
        ),
      ),
    );
  }
}
