import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

class GoogleProfile {
  final String name;
  final String email;
  final String? photoUrl;
  GoogleProfile({required this.name, required this.email, this.photoUrl});
}

class BrowserGoogleOAuth {
  static String _randomUrlSafe(int len) {
    final rng = Random.secure();
    final bytes = List<int>.generate(len, (_) => rng.nextInt(256));
    return base64UrlEncode(bytes).replaceAll('=', '');
  }

  static Future<GoogleProfile?> signIn({
    required String clientId,
    String? clientSecret,
    bool forceAccountChooser = false,
  }) async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final redirectUri = 'http://127.0.0.1:${server.port}';
    final verifier = _randomUrlSafe(48);
    final challenge = base64UrlEncode(sha256.convert(utf8.encode(verifier)).bytes).replaceAll('=', '');

    final authUri = Uri.https('accounts.google.com', '/o/oauth2/v2/auth', {
      'client_id': clientId,
      'redirect_uri': redirectUri,
      'response_type': 'code',
      'scope': 'openid email profile',
      'code_challenge': challenge,
      'code_challenge_method': 'S256',
      if (forceAccountChooser) 'prompt': 'select_account',
    });

    final launched = await launchUrl(authUri, mode: LaunchMode.externalApplication);
    if (!launched) {
      await server.close(force: true);
      throw Exception('Could not open browser for Google Sign-In');
    }

    String? code;
    String? err;
    try {
      await for (final req in server.timeout(const Duration(minutes: 2))) {
        code = req.uri.queryParameters['code'];
        err = req.uri.queryParameters['error'];
        req.response
          ..statusCode = 200
          ..headers.contentType = ContentType.html
          ..write('<html><body style="font-family:sans-serif;text-align:center;padding:48px;background:#1A1108;color:#EFE3D6;"><h2>OpenPhotos</h2><p>${code != null ? "Signed in! Return to OpenPhotos now." : "Sign-in cancelled or failed."}</p></body></html>');
        await req.response.close();
        break;
      }
    } finally {
      await server.close(force: true);
    }

    if (err != null) throw Exception('Google OAuth error: $err');
    if (code == null) return null;

    final body = {
      'client_id': clientId,
      'code': code,
      'code_verifier': verifier,
      'grant_type': 'authorization_code',
      'redirect_uri': redirectUri,
      if (clientSecret != null && clientSecret.isNotEmpty) 'client_secret': clientSecret,
    };
    final tokenRes = await http.post(Uri.parse('https://oauth2.googleapis.com/token'), body: body);
    final tokenData = jsonDecode(tokenRes.body);
    final accessToken = tokenData['access_token'];
    if (accessToken == null) {
      throw Exception('Token exchange failed: ${tokenData['error_description'] ?? tokenRes.body}');
    }

    final userRes = await http.get(
      Uri.parse('https://www.googleapis.com/oauth2/v2/userinfo'),
      headers: {'Authorization': 'Bearer $accessToken'},
    );
    final u = jsonDecode(userRes.body);
    return GoogleProfile(
      name: (u['name'] ?? u['email'] ?? 'Google User').toString(),
      email: (u['email'] ?? '').toString(),
      photoUrl: u['picture']?.toString(),
    );
  }
}
