import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/db/database_helper.dart';
import 'startup/app_startup_screen.dart';
import 'theme/app_theme.dart';

class VentasExpressApp extends StatefulWidget {
  const VentasExpressApp({super.key, this.dbHelper});

  final DatabaseHelper? dbHelper;

  @override
  State<VentasExpressApp> createState() => _VentasExpressAppState();
}

class _VentasExpressAppState extends State<VentasExpressApp> {
  static const _themeModeKey = 've_theme_mode_v1';
  ThemeMode _themeMode = ThemeMode.light;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _loadThemeMode();
  }

  Future<void> _loadThemeMode() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_themeModeKey);
    final loaded = switch (raw) {
      'dark' => ThemeMode.dark,
      _ => ThemeMode.light,
    };
    if (!mounted) {
      return;
    }
    setState(() {
      _themeMode = loaded;
      _ready = true;
    });
  }

  Future<void> _toggleThemeMode() async {
    final next = _themeMode == ThemeMode.dark
        ? ThemeMode.light
        : ThemeMode.dark;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _themeModeKey,
      next == ThemeMode.dark ? 'dark' : 'light',
    );
    if (!mounted) {
      return;
    }
    setState(() {
      _themeMode = next;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) {
      return const MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Scaffold(body: Center(child: CircularProgressIndicator())),
      );
    }

    return MaterialApp(
      title: 'Ventas Express',
      debugShowCheckedModeBanner: false,
      theme: buildVentasExpressTheme(),
      darkTheme: buildVentasExpressDarkTheme(),
      themeMode: _themeMode,
      home: AppStartupScreen(
        dbHelper: widget.dbHelper,
        currentThemeMode: _themeMode,
        onToggleThemeMode: _toggleThemeMode,
      ),
    );
  }
}
