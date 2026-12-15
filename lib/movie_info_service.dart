// movie_info_service.dart - BUILD 254 ANDROID

import 'dart:convert';
import 'package:http/http.dart' as http;

class MovieInfoService {
  const MovieInfoService();

  Future<Map<String, dynamic>> getMovieInfo({
    required String dns,
    required String username,
    required String password,
    required String movieId,
  }) async {
    var address = dns.trim();

    if (!address.startsWith('http://') &&
        !address.startsWith('https://')) {
      address = 'https://$address';
    }

    final base = Uri.tryParse(address);

    if (base == null ||
        !['http', 'https'].contains(base.scheme) ||
        base.host.isEmpty ||
        base.userInfo.isNotEmpty ||
        base.hasQuery ||
        base.hasFragment ||
        movieId.trim().isEmpty) {
      throw StateError('INVALID_MOVIE_REQUEST');
    }

    final endpoint = base.replace(
      path: '${base.path.replaceFirst(RegExp(r'/+$'), '')}/player_api.php',
      queryParameters: {
        'username': username,
        'password': password,
        'action': 'get_vod_info',
        'vod_id': movieId,
      },
    );

    final client = http.Client();

    try {
      final request = http.Request('GET', endpoint)
        ..followRedirects = false
        ..headers.addAll({
          'User-Agent': 'Mozilla/5.0',
          'Accept': 'application/json',
        });

      final response = await client
          .send(request)
          .timeout(const Duration(seconds: 15));

      if (response.statusCode != 200) {
        throw StateError('MOVIE_INFO_UNAVAILABLE');
      }

      final body = await response.stream
          .bytesToString()
          .timeout(const Duration(seconds: 15));

      final data = jsonDecode(body);

      if (data is! Map<String, dynamic>) {
        throw StateError('INVALID_MOVIE_INFO');
      }

      return data;
    } catch (_) {
      throw StateError('MOVIE_INFO_UNAVAILABLE');
    } finally {
      client.close();
    }
  }
}
