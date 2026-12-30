import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'src/about.dart';
import 'src/api.dart';
import 'src/farm_screen.dart';
import 'src/login_screen.dart';
import 'src/messages.dart';
import 'src/models.dart';
import 'src/notifications.dart';
import 'src/widgets.dart';

const _apiUrl = String.fromEnvironment('API_URL', defaultValue: 'http://localhost:3000');
const _tokenKey = 'token';

void main() {
  WidgetsFlutterBinding.ensureInitialized(); // the licence text is an asset
  registerLicenses();
  runApp(const HappyFarmApp());
}

class HappyFarmApp extends StatefulWidget {
  // Handed in by tests.
  final ApiClient? api;
  final ReadyReminder? reminder;
  const HappyFarmApp({super.key, this.api, this.reminder});

  @override
  State<HappyFarmApp> createState() => _HappyFarmAppState();
}

class _HappyFarmAppState extends State<HappyFarmApp> {
  final _storage = const FlutterSecureStorage(); // iOS Keychain
  late final _api = widget.api ?? ApiClient(baseUrl: _apiUrl);
  late final _reminder = widget.reminder ?? ReadyReminder(LocalNotificationScheduler());
  late Future<Farm?> _start = _restoreSession();
  Farm? _farm;

  Future<Farm?> _restoreSession() async {
    final token = await _storage.read(key: _tokenKey);
    if (token == null) return null;
    _api.token = token;
    try {
      return await _api.farm();
    } on ApiException catch (e) {
      // Only a rejected token logs the player out; a network error must not.
      if (e.status == 401) {
        await _storage.delete(key: _tokenKey);
        _reminder.cancel();
        return null;
      }
      rethrow;
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Ферма 2007',
      theme: farmTheme(),
      home: FutureBuilder<Farm?>(
        future: _start,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Scaffold(body: Center(child: CircularProgressIndicator()));
          }
          if (snap.hasError) {
            return Scaffold(
              body: RetryPanel(
                text: snap.error is ApiException ? localize((snap.error! as ApiException).message) : '${snap.error}',
                onRetry: () => setState(() => _start = _restoreSession()),
              ),
            );
          }
          final farm = _farm ?? snap.data;
          if (farm != null) return FarmScreen(api: _api, initial: farm, reminder: _reminder);
          return LoginScreen(
            api: _api,
            saveToken: (t) => _storage.write(key: _tokenKey, value: t),
            onLoggedIn: (f) => setState(() => _farm = f),
          );
        },
      ),
    );
  }
}
