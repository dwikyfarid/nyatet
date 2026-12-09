import 'package:http/http.dart' as http;

/// `true` bila cookie sesi dipegang browser, bukan oleh app.
const bool kBrowserCookies = false;

http.Client createAuthHttpClient() => http.Client();
