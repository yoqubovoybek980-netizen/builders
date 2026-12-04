import 'dart:convert';
import 'package:http/http.dart' as http;

class ApiService {
  // Standart manzil o'zgarmagan. Boshqa serverga ulash uchun:
  //   flutter build web --dart-define=API_BASE_URL=https://sizning-domen.uz/api
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://useable-twice-petty.ngrok-free.dev/api',
  );

  static const Map<String, String> _ngrokHeader = {
    'ngrok-skip-browser-warning': 'true',
  };

  // ---------- AUTH ----------

  static Future<Map<String, dynamic>> register({
    required String name,
    required String phone,
    required String password,
    required String role,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/auth/register'),
      headers: {'Content-Type': 'application/json', ..._ngrokHeader},
      body: jsonEncode({
        'name': name,
        'phone': phone,
        'password': password,
        'role': role,
      }),
    );

    final data = jsonDecode(response.body);
    return {
      'success': response.statusCode == 201,
      'message': data['message'] ?? 'Xatolik yuz berdi',
      'data': data,
    };
  }

  static Future<Map<String, dynamic>> login({
    required String phone,
    required String password,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/auth/login'),
      headers: {'Content-Type': 'application/json', ..._ngrokHeader},
      body: jsonEncode({
        'phone': phone,
        'password': password,
      }),
    );

    final data = jsonDecode(response.body);
    return {
      'success': response.statusCode == 200,
      'message': data['message'] ?? 'Xatolik yuz berdi',
      'data': data,
    };
  }

  static Future<void> updateLocation({
    required String token,
    required double lat,
    required double lng,
  }) async {
    try {
      await http.post(
        Uri.parse('$baseUrl/auth/update-location'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
          ..._ngrokHeader,
        },
        body: jsonEncode({'lat': lat, 'lng': lng}),
      );
    } catch (e) {
      // jim o'tkazamiz
    }
  }

  static Future<void> heartbeat({required String token}) async {
    try {
      await http.post(
        Uri.parse('$baseUrl/auth/heartbeat'),
        headers: {'Authorization': 'Bearer $token', ..._ngrokHeader},
      );
    } catch (e) {
      // jim o'tkazamiz
    }
  }

  static Future<Map<String, dynamic>> getAllDrivers({required String token}) async {
    final response = await http.get(
      Uri.parse('$baseUrl/auth/drivers-list'),
      headers: {'Authorization': 'Bearer $token', ..._ngrokHeader},
    );
    final data = jsonDecode(response.body);
    return {
      'success': response.statusCode == 200,
      'data': data,
    };
  }

  static Future<Map<String, dynamic>> getProfile({required String token}) async {
    final response = await http.get(
      Uri.parse('$baseUrl/auth/profile'),
      headers: {'Authorization': 'Bearer $token', ..._ngrokHeader},
    );
    final data = jsonDecode(response.body);
    return {
      'success': response.statusCode == 200,
      'message': data['message'] ?? '',
      'data': data,
    };
  }

  static Future<Map<String, dynamic>> updateProfile({
    required String token,
    String? name,
    String? username,
    String? phone,
    String? profilePhoto,
  }) async {
    final body = <String, dynamic>{};
    if (name != null) body['name'] = name;
    if (username != null) body['username'] = username;
    if (phone != null) body['phone'] = phone;
    if (profilePhoto != null) body['profilePhoto'] = profilePhoto;

    final response = await http.put(
      Uri.parse('$baseUrl/auth/profile'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
        ..._ngrokHeader,
      },
      body: jsonEncode(body),
    );
    final data = jsonDecode(response.body);
    return {
      'success': response.statusCode == 200,
      'message': data['message'] ?? 'Xatolik yuz berdi',
      'data': data,
    };
  }

  static Future<Map<String, dynamic>> changePassword({
    required String token,
    required String oldPassword,
    required String newPassword,
  }) async {
    final response = await http.put(
      Uri.parse('$baseUrl/auth/change-password'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
        ..._ngrokHeader,
      },
      body: jsonEncode({'oldPassword': oldPassword, 'newPassword': newPassword}),
    );
    final data = jsonDecode(response.body);
    return {
      'success': response.statusCode == 200,
      'message': data['message'] ?? 'Xatolik yuz berdi',
      'data': data,
    };
  }

  // ---------- RIDES ----------

  static Future<Map<String, dynamic>> requestRide({
    required String token,
    required double pickupLat,
    required double pickupLng,
    required double destLat,
    required double destLng,
    required String destinationText,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/rides/request'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
        ..._ngrokHeader,
      },
      body: jsonEncode({
        'pickupLat': pickupLat,
        'pickupLng': pickupLng,
        'destLat': destLat,
        'destLng': destLng,
        'destinationText': destinationText,
      }),
    );

    final data = jsonDecode(response.body);
    return {
      'success': response.statusCode == 201,
      'message': data['message'] ?? 'Xatolik yuz berdi',
      'data': data,
    };
  }

  static Future<Map<String, dynamic>> getRideStatus({
    required String token,
    required String rideId,
  }) async {
    final response = await http.get(
      Uri.parse('$baseUrl/rides/$rideId'),
      headers: {'Authorization': 'Bearer $token', ..._ngrokHeader},
    );

    final data = jsonDecode(response.body);
    return {
      'success': response.statusCode == 200,
      'message': data['message'] ?? '',
      'data': data,
    };
  }

  static Future<Map<String, dynamic>> getPendingRides({
    required String token,
    double? lat,
    double? lng,
  }) async {
    String url = '$baseUrl/rides/pending/list';
    if (lat != null && lng != null) {
      url += '?lat=$lat&lng=$lng';
    }
    final response = await http.get(
      Uri.parse(url),
      headers: {'Authorization': 'Bearer $token', ..._ngrokHeader},
    );

    final data = jsonDecode(response.body);
    return {
      'success': response.statusCode == 200,
      'message': data['message'] ?? '',
      'data': data,
    };
  }

  static Future<Map<String, dynamic>> acceptRide({
    required String token,
    required String rideId,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/rides/$rideId/accept'),
      headers: {'Authorization': 'Bearer $token', ..._ngrokHeader},
    );

    final data = jsonDecode(response.body);
    return {
      'success': response.statusCode == 200,
      'message': data['message'] ?? 'Xatolik yuz berdi',
      'data': data,
    };
  }

  static Future<Map<String, dynamic>> completeRide({
    required String token,
    required String rideId,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/rides/$rideId/complete'),
      headers: {'Authorization': 'Bearer $token', ..._ngrokHeader},
    );

    final data = jsonDecode(response.body);
    return {
      'success': response.statusCode == 200,
      'message': data['message'] ?? 'Xatolik yuz berdi',
      'data': data,
    };
  }

  static Future<Map<String, dynamic>> cancelRide({
    required String token,
    required String rideId,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/rides/$rideId/cancel'),
      headers: {'Authorization': 'Bearer $token', ..._ngrokHeader},
    );

    final data = jsonDecode(response.body);
    return {
      'success': response.statusCode == 200,
      'message': data['message'] ?? 'Xatolik yuz berdi',
      'data': data,
    };
  }

  static Future<Map<String, dynamic>> rateRide({
    required String token,
    required String rideId,
    required int rating,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/rides/$rideId/rate'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
        ..._ngrokHeader,
      },
      body: jsonEncode({'rating': rating}),
    );
    final data = jsonDecode(response.body);
    return {
      'success': response.statusCode == 200,
      'message': data['message'] ?? 'Xatolik yuz berdi',
      'data': data,
    };
  }
}
