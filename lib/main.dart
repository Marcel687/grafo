import 'package:flutter/material.dart';
import 'package:grafo/home.dart';

void main() {
  runApp(const MainApp());
}

class MainApp extends StatelessWidget {
  const MainApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'TSP — Viajante Genético',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF121212),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF7C83FD),
          secondary: Color(0xFF26C6DA),
          surface: Color(0xFF1E1E2E),
          error: Color(0xFFEF5350),
        ),
        fontFamily: 'Roboto',
      ),
      home: const Home(),
    );
  }
}
