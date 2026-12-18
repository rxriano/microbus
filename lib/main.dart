// App entry point: starts Firebase, loads the stores and runs MicrobusApp.
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:microbus/app.dart';
import 'package:microbus/auth/auth_controller.dart';
import 'package:microbus/data/app_store.dart';
import 'package:microbus/data/ledger.dart';
import 'package:microbus/data/trip_state.dart';
import 'package:microbus/firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  final prefs = await SharedPreferences.getInstance();
  final store = AppStore(prefs);
  final ledger = Ledger(prefs);
  // init() runs before the trip is loaded, so the trip sees the signed-in
  // account's lines. It reads the profile saved on the phone, so it is quick
  // and works offline.
  final auth = AuthController(prefs, store, ledger);
  await auth.init();
  final trip = TripState(store, prefs, ledger);
  runApp(MicrobusApp(store, trip, auth));
}
