// Placeholder shown to customer accounts until the customer app exists.
import 'package:flutter/material.dart';

import 'package:microbus/auth/auth_controller.dart';

class CustomerSoonScreen extends StatelessWidget {
  final AuthController auth;
  const CustomerSoonScreen(this.auth, {super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('microbus')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.hourglass_top, size: 64),
              const SizedBox(height: 16),
              Text('أهلاً ${auth.displayName}',
                  style: const TextStyle(
                      fontSize: 22, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              const Text('تطبيق الزبون قريباً',
                  style: TextStyle(fontSize: 18)),
              const SizedBox(height: 24),
              FilledButton.tonalIcon(
                icon: const Icon(Icons.logout),
                label: const Text('تسجيل الخروج'),
                onPressed: auth.signOut,
              ),
            ]),
          ),
        ),
      );
}
