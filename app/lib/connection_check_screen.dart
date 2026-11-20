import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import 'config/env.dart';
import 'l10n/app_localizations.dart';

/// Temporary landing screen that verifies the app can reach Supabase with the
/// configured URL and publishable key. Replaced by sign-in in M1.
class ConnectionCheckScreen extends StatefulWidget {
  const ConnectionCheckScreen({super.key});

  @override
  State<ConnectionCheckScreen> createState() => _ConnectionCheckScreenState();
}

class _ConnectionCheckScreenState extends State<ConnectionCheckScreen> {
  late Future<void> _check = _ping();

  /// The Auth health endpoint returns 200 only if the URL is reachable and the
  /// API key is accepted (an invalid key returns 401).
  Future<void> _ping() async {
    final response = await http
        .get(
          Uri.parse('${Env.supabaseUrl}/auth/v1/health'),
          headers: {'apikey': Env.supabasePublishableKey},
        )
        .timeout(const Duration(seconds: 10));
    if (response.statusCode != 200) {
      throw Exception('HTTP ${response.statusCode}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.appTitle)),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: FutureBuilder<void>(
            future: _check,
            builder: (context, snapshot) {
              final host = Uri.parse(Env.supabaseUrl).host;
              if (snapshot.connectionState != ConnectionState.done) {
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const CircularProgressIndicator(),
                    const SizedBox(height: 16),
                    Text(l10n.connectionChecking),
                  ],
                );
              }
              final ok = !snapshot.hasError;
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    ok ? Icons.check_circle : Icons.error,
                    size: 64,
                    color: ok ? Colors.green : Theme.of(context).colorScheme.error,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    ok ? l10n.connectionOk : l10n.connectionFailed,
                    style: Theme.of(context).textTheme.titleMedium,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(l10n.connectionTarget(host)),
                  if (!ok) ...[
                    const SizedBox(height: 8),
                    Text('${snapshot.error}', textAlign: TextAlign.center),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: () => setState(() => _check = _ping()),
                      child: Text(l10n.retry),
                    ),
                  ],
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
