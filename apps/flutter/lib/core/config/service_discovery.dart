import 'dart:convert';

import 'package:http/http.dart' as http;

import 'service_config.dart';

/// HTTPS discovery never carries sessions or media credentials. The temporary
/// IP has its own publicly trusted certificate; TLS verification stays enabled.
const serviceDiscoveryUrls = [
  'https://78.186.241.146/berilyon-client/next/service.json',
  'https://qubezone.com/berilyon-client/next/service.json',
  // Temporary recovery source while the IP certificate installation is pending.
  'https://neither-material-isolation-pros.trycloudflare.com/berilyon-client/next/service.json',
];

Future<ServiceConfig> discoverServiceConfig({
  http.Client? client,
  Duration timeout = const Duration(seconds: 6),
}) async {
  final transport = client ?? http.Client();
  try {
    for (final address in serviceDiscoveryUrls) {
      try {
        final config = await (() async {
          final request = http.Request('GET', Uri.parse(address))
            ..followRedirects = false;
          final response = await transport.send(request);
          if (response.statusCode != 200) {
            throw const FormatException('Service discovery failed');
          }
          final bytes = <int>[];
          await for (final data in response.stream) {
            if (bytes.length + data.length > 2048) {
              throw const FormatException('Service configuration too large');
            }
            bytes.addAll(data);
          }
          final j = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
          if (j['schemaVersion'] != 1) {
            throw const FormatException('Unsupported service configuration');
          }
          return ServiceConfig(
            j['appUrl'] as String,
            approvedPreview: j['testPreview'] == true,
          );
        })().timeout(timeout);
        return config;
      } catch (_) {
        // An unavailable address cannot prevent trying the next trusted source.
      }
    }
    throw const FormatException('Berilyon service discovery unavailable');
  } finally {
    if (client == null) transport.close();
  }
}
