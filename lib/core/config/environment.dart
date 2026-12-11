import 'package:flutter_riverpod/flutter_riverpod.dart';

enum DataSource { mock, live }

class AppEnvironment {
  const AppEnvironment({
    this.source = DataSource.mock,
    this.apiBaseUrl = '',
    this.oauthRedirectUri = '',
    this.publicWebUrl = '',
  });

  factory AppEnvironment.fromDefines() {
    const source = String.fromEnvironment('DATA_SOURCE', defaultValue: 'mock');
    const apiBaseUrl = String.fromEnvironment('API_BASE_URL');
    const oauthRedirectUri = String.fromEnvironment('OAUTH_REDIRECT_URI');
    return switch (source) {
      'mock' => const AppEnvironment(),
      'live' => AppEnvironment(
        source: DataSource.live,
        apiBaseUrl: apiBaseUrl,
        oauthRedirectUri: oauthRedirectUri,
        publicWebUrl: const String.fromEnvironment('PUBLIC_WEB_URL'),
      ),
      _ => throw StateError('DATA_SOURCE must be mock or live'),
    };
  }

  final DataSource source;
  final String apiBaseUrl;
  final String oauthRedirectUri;
  final String publicWebUrl;
  Uri passLink(String code) => _webLink(Uri(pathSegments: ['', 'pass', code]));

  /// The web guest page for an event's [shareToken], as the web builds it
  /// (`/e/<token>`), personal to one guest when [code] is given.
  Uri eventLink(String shareToken, {String? code}) => _webLink(
    Uri(
      pathSegments: ['', 'e', shareToken],
      queryParameters: code == null ? null : {'code': code},
    ),
  );

  /// Resolves [route] against [publicWebUrl] when it's a plain https origin;
  /// otherwise returns the bare path.
  Uri _webLink(Uri route) {
    final origin = Uri.tryParse(publicWebUrl);
    return origin != null &&
            origin.scheme == 'https' &&
            origin.host.isNotEmpty &&
            origin.userInfo.isEmpty
        ? origin.resolveUri(route)
        : route;
  }

  Uri? get oauthCallback {
    final uri = Uri.tryParse(oauthRedirectUri);
    if (!isLive ||
        uri == null ||
        uri.scheme != 'https' ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.path != '/auth/callback' ||
        uri.hasQuery ||
        uri.hasFragment) {
      return null;
    }
    return uri;
  }

  bool get isLive => source == DataSource.live;
}

final environmentProvider = Provider<AppEnvironment>(
  (_) => const AppEnvironment(),
);
