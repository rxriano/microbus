// Root widget: theme, right-to-left layout, and the gate that picks the screen for the sign-in state.
import 'package:flutter/material.dart';

import 'package:microbus/auth/auth_controller.dart';
import 'package:microbus/auth/auth_screen.dart';
import 'package:microbus/auth/customer_soon_screen.dart';
import 'package:microbus/data/app_store.dart';
import 'package:microbus/data/trip_state.dart';
import 'package:microbus/features/trip/trip_screen.dart';

ThemeData _theme(Brightness b) => ThemeData(
      useMaterial3: true,
      // Falls back to the system font until the Cairo font files are added.
      fontFamily: 'Cairo',
      colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFFFB300), // taxi yellow
          brightness: b),
      appBarTheme: const AppBarTheme(centerTitle: true),
    );

class MicrobusApp extends StatelessWidget {
  final AppStore store;
  final TripState trip;
  final AuthController auth;
  const MicrobusApp(this.store, this.trip, this.auth, {super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (context, _) => MaterialApp(
          debugShowCheckedModeBanner: false,
          themeMode: store.dark ? ThemeMode.dark : ThemeMode.light,
          theme: _theme(Brightness.light),
          darkTheme: _theme(Brightness.dark),
          builder: (c, child) =>
              Directionality(textDirection: TextDirection.rtl, child: child!),
          home: RootGate(auth, store, trip),
        ),
      );
}

// Decides what to show first: loading, login, customer placeholder, or the app.
class RootGate extends StatelessWidget {
  final AuthController auth;
  final AppStore store;
  final TripState trip;
  const RootGate(this.auth, this.store, this.trip, {super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: auth,
        builder: (context, _) {
          switch (auth.status) {
            case AuthStatus.loading:
              return const Scaffold(
                  body: Center(child: CircularProgressIndicator()));
            case AuthStatus.signedOut:
              return AuthScreen(auth);
            case AuthStatus.customer:
              return CustomerSoonScreen(auth);
            case AuthStatus.driver:
            case AuthStatus.guest:
              return TripScreen(store, trip, auth);
          }
        },
      );
}
