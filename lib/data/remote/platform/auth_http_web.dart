import 'package:http/browser_client.dart';
import 'package:http/http.dart' as http;

/// `true` bila cookie sesi dipegang browser, bukan oleh app.
const bool kBrowserCookies = true;

http.Client createAuthHttpClient() => BrowserClient()..withCredentials = true;
