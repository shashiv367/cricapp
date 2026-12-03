import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;
import 'package:http/http.dart' as http;

class ApiException implements Exception {
  final String message;
  final int? statusCode;
  final Uri? uri;
  final bool isNetworkError;
  final bool isTimeout;

  const ApiException(
    this.message, {
    this.statusCode,
    this.uri,
    this.isNetworkError = false,
    this.isTimeout = false,
  });

  @override
  String toString() => message;
}

class ApiService {
  static const String baseUrl = 'https://ballista-4d2o.onrender.com/api';
  static const Duration _defaultTimeout = Duration(seconds: 20);
  static const Duration _coldStartTimeout = Duration(seconds: 60);

  /// Test backend connectivity (use explicitly on startup or diagnostics screen)
  static Future<bool> testConnection({
    Duration timeout = const Duration(seconds: 10),
  }) async {
    final uri = Uri.parse('$baseUrl/health');
    try {
      developer.log('🔵 [API] GET $uri');
      final response = await http.get(uri).timeout(timeout);
      developer.log('✅ [API] Health check status: ${response.statusCode}');
      return response.statusCode >= 200 && response.statusCode < 300;
    } catch (e) {
      developer.log('❌ [API] Health check failed: $e');
      return false;
    }
  }

  static Map<String, String> _buildHeaders({String? token}) {
    return <String, String>{
      'Content-Type': 'application/json',
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
    };
  }

  static Future> _sendRequest({
    required String method,
    required Uri uri,
    String? token,
    Object? body,
    Duration timeout = _defaultTimeout,
  }) async {
    final headers = _buildHeaders(token: token);
    final encodedBody = body == null ? null : json.encode(body);

    developer.log('🔵 [API] $method $uri');

    try {
      late final http.Response response;

      switch (method) {
        case 'GET':
          response = await http.get(uri, headers: headers).timeout(timeout);
          break;
        case 'POST':
          response = await http
              .post(uri, headers: headers, body: encodedBody)
              .timeout(timeout);
          break;
        case 'PUT':
          response = await http
              .put(uri, headers: headers, body: encodedBody)
              .timeout(timeout);
          break;
        case 'DELETE':
          response =
              await http.delete(uri, headers: headers).timeout(timeout);
          break;
        default:
          throw ApiException('Unsupported HTTP method: $method', uri: uri);
      }

      developer.log('🔵 [API] Response ${response.statusCode} from $uri');
      return _parseResponse(response, uri);
    } on ApiException {
      rethrow;
    } on TimeoutException catch (e, stackTrace) {
      developer.log(
        '❌ [API] Timeout ($method $uri): $e',
        error: e,
        stackTrace: stackTrace,
      );
      throw ApiException(
        'Request timed out. The server may be waking up from cold start—please try again.',
        uri: uri,
        isTimeout: true,
      );
    } on http.ClientException catch (e, stackTrace) {
      developer.log(
        '❌ [API] ClientException ($method $uri): ${e.message}',
        error: e,
        stackTrace: stackTrace,
      );
      throw ApiException(
        'Network error: ${e.message}. Check your internet connection.',
        uri: uri,
        isNetworkError: true,
      );
    } on FormatException catch (e, stackTrace) {
      developer.log(
        '❌ [API] FormatException ($method $uri): $e',
        error: e,
        stackTrace: stackTrace,
      );
      throw ApiException(
        'Invalid request or response encoding.',
        uri: uri,
      );
    } catch (e, stackTrace) {
      developer.log(
        '❌ [API] Unexpected error ($method $uri): $e',
        error: e,
        stackTrace: stackTrace,
      );
      throw ApiException(
        'Unexpected error occurred while contacting the server.',
        uri: uri,
      );
    }
  }

  static Map<String, dynamic> _parseResponse(http.Response response, Uri uri) {
    final isSuccess = response.statusCode >= 200 && response.statusCode < 300;

    if (response.body.trim().isEmpty) {
      if (isSuccess) {
        return <String, dynamic>{'success': true};
      }
      throw ApiException(
        'Server returned an empty error response (HTTP ${response.statusCode}).',
        statusCode: response.statusCode,
        uri: uri,
      );
    }

    final dynamic decoded;
    try {
      decoded = json.decode(response.body);
    } on FormatException {
      developer.log('❌ [API] Non-JSON response body: ${response.body}');
      throw ApiException(
        isSuccess
            ? 'Failed to parse server response.'
            : 'Request failed (HTTP ${response.statusCode}).',
        statusCode: response.statusCode,
        uri: uri,
      );
    }

    if (decoded is! Map<String, dynamic>) {
      if (isSuccess) {
        return <String, dynamic>{'data': decoded};
      }
      throw ApiException(
        'Request failed with unexpected payload (HTTP ${response.statusCode}).',
        statusCode: response.statusCode,
        uri: uri,
      );
    }

    if (!isSuccess) {
      final errorMsg = (decoded['message'] ??
              decoded['error'] ??
              'Request failed (HTTP ${response.statusCode})')
          .toString();
      developer.log('❌ [API] HTTP ${response.statusCode}: $errorMsg');
      throw ApiException(
        errorMsg,
        statusCode: response.statusCode,
        uri: uri,
      );
    }

    return decoded;
  }

  // Auth endpoints
  static Future> signup({
    required String email,
    required String password,
    required String role,
    String? fullName,
    String? phone,
  }) {
    return _sendRequest(
      method: 'POST',
      uri: Uri.parse('$baseUrl/auth/signup'),
      timeout: _coldStartTimeout,
      body: {
        'email': email,
        'password': password,
        'role': role,
        if (fullName != null) 'fullName': fullName,
        if (phone != null) 'phone': phone,
      },
    );
  }

  static Future> login({
    required String email,
    required String password,
  }) {
    return _sendRequest(
      method: 'POST',
      uri: Uri.parse('$baseUrl/auth/login'),
      timeout: _coldStartTimeout,
      body: {
        'email': email,
        'password': password,
      },
    );
  }

  static Future> getProfile(String token) {
    return _sendRequest(
      method: 'GET',
      uri: Uri.parse('$baseUrl/auth/profile'),
      token: token,
    );
  }

  static Future> updateProfile({
    required String token,
    String? fullName,
    String? phone,
    String? email,
    String? profilePictureUrl,
    String? teamName,
  }) {
    final body = <String, dynamic>{
      if (fullName != null) 'fullName': fullName,
      if (phone != null) 'phone': phone,
      if (email != null) 'email': email,
      if (profilePictureUrl != null) 'profilePictureUrl': profilePictureUrl,
      if (teamName != null) 'teamName': teamName,
    };

    return _sendRequest(
      method: 'PUT',
      uri: Uri.parse('$baseUrl/auth/profile'),
      token: token,
      body: body,
    );
  }

  // Location endpoints
  static Future> listLocations(String token) {
    return _sendRequest(
      method: 'GET',
      uri: Uri.parse('$baseUrl/locations'),
      token: token,
    );
  }

  static Future> createOrGetLocation({
    required String token,
    required String name,
    String? address,
    String? city,
    String? state,
    String? country,
  }) {
    return _sendRequest(
      method: 'POST',
      uri: Uri.parse('$baseUrl/locations'),
      token: token,
      body: {
        'name': name,
        if (address != null) 'address': address,
        if (city != null) 'city': city,
        if (state != null) 'state': state,
        if (country != null) 'country': country,
      },
    );
  }

  // Player endpoints
  static Future> listPlayers(String token) {
    return _sendRequest(
      method: 'GET',
      uri: Uri.parse('$baseUrl/players'),
      token: token,
    );
  }

  static Future> getPlayerStats({
    required String token,
    required String playerId,
  }) {
    return _sendRequest(
      method: 'GET',
      uri: Uri.parse('$baseUrl/players/$playerId/stats'),
      token: token,
    );
  }

  static Future> updatePlayerProfile({
    required String token,
    required String playerId,
    String? fullName,
    String? phone,
    String? email,
  }) {
    return _sendRequest(
      method: 'PUT',
      uri: Uri.parse('$baseUrl/players/$playerId/profile'),
      token: token,
      body: {
        if (fullName != null) 'fullName': fullName,
        if (phone != null) 'phone': phone,
        if (email != null) 'email': email,
      },
    );
  }

  // Umpire endpoints
  static Future> createMatch({
    required String token,
    required String teamAName,
    required String teamBName,
    String? locationId,
    String? locationName,
    int overs = 20,
    String? date,
  }) {
    return _sendRequest(
      method: 'POST',
      uri: Uri.parse('$baseUrl/umpire/matches'),
      token: token,
      body: {
        'teamAName': teamAName,
        'teamBName': teamBName,
        if (locationId != null) 'locationId': locationId,
        if (locationName != null) 'locationName': locationName,
        'overs': overs,
        if (date != null) 'date': date,
      },
    );
  }

  static Future> listUmpireMatches(String token) {
    return _sendRequest(
      method: 'GET',
      uri: Uri.parse('$baseUrl/umpire/matches'),
      token: token,
    );
  }

  static Future> getMatchDetails({
    required String token,
    required String matchId,
  }) {
    return _sendRequest(
      method: 'GET',
      uri: Uri.parse('$baseUrl/umpire/matches/$matchId'),
      token: token,
    );
  }

  static Future> updateMatchScore({
    required String token,
    required String matchId,
    int? teamAScore,
    int? teamAWkts,
    double? teamAOvers,
    int? teamBScore,
    int? teamBWkts,
    double? teamBOvers,
    int? target,
  }) {
    return _sendRequest(
      method: 'PUT',
      uri: Uri.parse('$baseUrl/umpire/matches/$matchId/score'),
      token: token,
      body: {
        if (teamAScore != null) 'teamAScore': teamAScore,
        if (teamAWkts != null) 'teamAWkts': teamAWkts,
        if (teamAOvers != null) 'teamAOvers': teamAOvers,
        if (teamBScore != null) 'teamBScore': teamBScore,
        if (teamBWkts != null) 'teamBWkts': teamBWkts,
        if (teamBOvers != null) 'teamBOvers': teamBOvers,
        if (target != null) 'target': target,
      },
    );
  }

  static Future> updateMatchStatus({
    required String token,
    required String matchId,
    required String status,
  }) {
    return _sendRequest(
      method: 'PUT',
      uri: Uri.parse('$baseUrl/umpire/matches/$matchId/status'),
      token: token,
      body: {'status': status},
    );
  }

  static Future> addPlayerToMatch({
    required String token,
    required String matchId,
    String? playerId,
    required String teamId,
    String? playerName,
  }) {
    return _sendRequest(
      method: 'POST',
      uri: Uri.parse('$baseUrl/umpire/matches/$matchId/players'),
      token: token,
      body: {
        if (playerId != null) 'playerId': playerId,
        'teamId': teamId,
        if (playerName != null) 'playerName': playerName,
      },
    );
  }

  static Future> deletePlayerFromMatch({
    required String token,
    required String matchId,
    required String playerStatId,
  }) {
    return _sendRequest(
      method: 'DELETE',
      uri: Uri.parse('$baseUrl/umpire/matches/$matchId/players/$playerStatId'),
      token: token,
    );
  }

  static Future> updatePlayerStats({
    required String token,
    required String matchId,
    required String playerStatId,
    int? runs,
    int? balls,
    int? fours,
    int? sixes,
    int? wickets,
    double? overs,
  }) {
    return _sendRequest(
      method: 'PUT',
      uri: Uri.parse('$baseUrl/umpire/matches/$matchId/player-stats/$playerStatId'),
      token: token,
      body: {
        if (runs != null) 'runs': runs,
        if (balls != null) 'balls': balls,
        if (fours != null) 'fours': fours,
        if (sixes != null) 'sixes': sixes,
        if (wickets != null) 'wickets': wickets,
        if (overs != null) 'overs': overs,
      },
    );
  }

  // User endpoints
  static Future> listMatches({
    required String token,
    String? status,
    int limit = 50,
  }) {
    final uri = Uri.parse('$baseUrl/user/matches').replace(queryParameters: {
      if (status != null) 'status': status,
      'limit': limit.toString(),
    });
    return _sendRequest(
      method: 'GET',
      uri: uri,
      token: token,
    );
  }

  static Future> getMatchScoreboard({
    required String token,
    required String matchId,
  }) {
    return _sendRequest(
      method: 'GET',
      uri: Uri.parse('$baseUrl/user/matches/$matchId/scoreboard'),
      token: token,
    );
  }
}
