import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'store.dart';
import 'ui/home_page.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  await AppStore.i.load();
  runApp(const ShadowTextApp());
}

class ShadowTextApp extends StatelessWidget {
  const ShadowTextApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppStore.i,
      builder: (context, _) {
        final store = AppStore.i;
        // The light theme is the dark one passed through a colour filter, so the
        // system bars are drawn the opposite way round.
        SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: store.light ? Brightness.dark : Brightness.light,
          systemNavigationBarColor: store.light ? const Color(0xFFFAFAEF) : Neon.bgDark,
          systemNavigationBarIconBrightness: store.light ? Brightness.dark : Brightness.light,
        ));
        return MaterialApp(
          title: 'ShadowText',
          debugShowCheckedModeBanner: false,
          theme: buildTheme(),
          locale: store.language == 'system' ? null : Locale(store.language),
          supportedLocales: const [Locale('en'), Locale('ar')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          builder: (context, child) => store.light
              ? ColorFiltered(colorFilter: lightFilter, child: child)
              : child!,
          home: const HomePage(),
        );
      },
    );
  }
}
