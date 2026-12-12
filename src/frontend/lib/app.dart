// Raíz de la aplicación: tema (claro/oscuro/sistema) y rutas con nombre.
// Las rutas que reciben argumentos (`/ficha`) sacan el terremoto de
// `ModalRoute.settings.arguments`.
import 'package:flutter/material.dart';
import 'package:frontend/resources/domain/gestor_app.dart';
import 'package:frontend/resources/models/modelos.dart';
import 'package:frontend/screens/home_screen.dart';
import 'package:frontend/screens/map_screen.dart';
import 'package:frontend/screens/ficha_screen.dart';
import 'package:frontend/resources/theme/app_theme.dart';

class App extends StatelessWidget {
  const App({super.key});

  ThemeData _tema(Brightness b) {
    final dark = b == Brightness.dark;
    return ThemeData(
      useMaterial3: true,
      brightness: b,
      colorScheme: ColorScheme.fromSeed(seedColor: azul, brightness: b),
      scaffoldBackgroundColor: dark ? const Color(0xFF0F172A) : const Color(0xFFF4F6F9),
      appBarTheme: AppBarTheme(
        backgroundColor: dark ? const Color(0xFF1E293B) : Colors.white,
        foregroundColor: dark ? Colors.white : const Color(0xFF0F172A),
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: dark ? Colors.white : const Color(0xFF0F172A)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: gestor,
        builder: (_, __) => MaterialApp(
          title: 'SISMO',
          debugShowCheckedModeBanner: false,
          themeMode: switch (gestor.config.tema) {
            TemaPreferido.claro => ThemeMode.light,
            TemaPreferido.oscuro => ThemeMode.dark,
            TemaPreferido.sistema => ThemeMode.system,
          },
          theme: _tema(Brightness.light),
          darkTheme: _tema(Brightness.dark),
          home: const HomePage(),
          routes: {
            '/mapa': (_) => const MapaPage(),
            '/ficha': (context) {
              final terremoto = ModalRoute.of(context)!.settings.arguments as Terremoto;
              return FichaPage(terremoto);
            },
          },
        ),
      );
}
