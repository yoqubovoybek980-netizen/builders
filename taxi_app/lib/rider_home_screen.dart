import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'dart:async';
import 'api_service.dart';
import 'rating_dialog.dart';
import 'profile_screen.dart';
import 'route_service.dart';
import 'notification_service.dart';

class RiderHomeScreen extends StatefulWidget {
  final String name;
  final String token;

  const RiderHomeScreen({super.key, required this.name, required this.token});

  @override
  State<RiderHomeScreen> createState() => _RiderHomeScreenState();
}

class _RiderHomeScreenState extends State<RiderHomeScreen> {
  LatLng? currentLocation;
  LatLng? pickupPoint;
  LatLng? destinationPoint;
  bool loadingLocation = true;
  String? errorMessage;
  final noteController = TextEditingController();
  final searchController = TextEditingController();

  String selectionMode = 'pickup';
  bool searching = false;

  final MapController mapController = MapController();

  String? activeRideId;
  String rideStatus = '';
  String? driverName;
  String? driverPhone;
  String? driverPhoto;
  num? driverRating;
  LatLng? driverLocation;
  num? price;
  num? distanceKm;
  bool ratingShown = false;
  bool acceptedNotified = false;
  Timer? statusTimer;
  Timer? heartbeatTimer;
  List<LatLng> routePoints = [];
  LatLng? lastRouteFor;

  @override
  void initState() {
    super.initState();
    NotificationService.requestPermission();
    _getCurrentLocation();
    heartbeatTimer = Timer.periodic(const Duration(seconds: 20), (timer) {
      ApiService.heartbeat(token: widget.token);
    });
    ApiService.heartbeat(token: widget.token);
  }

  @override
  void dispose() {
    noteController.dispose();
    searchController.dispose();
    statusTimer?.cancel();
    heartbeatTimer?.cancel();
    super.dispose();
  }

  Future<void> _getCurrentLocation() async {
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        setState(() {
          errorMessage = 'Joylashuv xizmati o\'chirilgan';
          loadingLocation = false;
        });
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          setState(() {
            errorMessage = 'Joylashuvga ruxsat berilmadi';
            loadingLocation = false;
          });
          return;
        }
      }

      Position position = await Geolocator.getCurrentPosition();
      setState(() {
        currentLocation = LatLng(position.latitude, position.longitude);
        pickupPoint = currentLocation;
        loadingLocation = false;
      });
    } catch (e) {
      setState(() {
        errorMessage = 'Xato: $e';
        loadingLocation = false;
      });
    }
  }

  void _goToMyLocation() {
    if (currentLocation == null) return;
    mapController.move(currentLocation!, 15);
    if (selectionMode == 'pickup') {
      setState(() {
        pickupPoint = currentLocation;
      });
    }
  }

  Future<void> _searchAddress() async {
    final query = searchController.text.trim();
    if (query.isEmpty) return;

    setState(() => searching = true);

    try {
      final response = await http.get(
        Uri.parse('https://nominatim.openstreetmap.org/search?q=${Uri.encodeComponent(query)}&format=json&limit=1'),
        headers: {'User-Agent': 'taxi_app'},
      );

      if (response.statusCode == 200) {
        final results = jsonDecode(response.body) as List;
        if (results.isNotEmpty) {
          final lat = double.parse(results[0]['lat']);
          final lon = double.parse(results[0]['lon']);
          final point = LatLng(lat, lon);

          setState(() {
            if (selectionMode == 'pickup') {
              pickupPoint = point;
            } else {
              destinationPoint = point;
            }
          });

          mapController.move(point, 15);
        } else {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Manzil topilmadi')),
            );
          }
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Qidirishda xato yuz berdi')),
        );
      }
    }

    if (mounted) setState(() => searching = false);
  }

  Future<void> _requestRide() async {
    if (pickupPoint == null || destinationPoint == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Iltimos, qayerdan va qayerga borishni belgilang')),
      );
      return;
    }

    final result = await ApiService.requestRide(
      token: widget.token,
      pickupLat: pickupPoint!.latitude,
      pickupLng: pickupPoint!.longitude,
      destLat: destinationPoint!.latitude,
      destLng: destinationPoint!.longitude,
      destinationText: noteController.text.trim(),
    );

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(result['message'])),
    );

    if (result['success']) {
      final ride = result['data']['ride'];
      setState(() {
        activeRideId = ride['_id'];
        rideStatus = ride['status'];
        price = ride['price'];
        distanceKm = ride['distanceKm'];
        driverName = null;
        driverPhone = null;
        driverPhoto = null;
        driverRating = null;
        driverLocation = null;
        routePoints = [];
        lastRouteFor = null;
        ratingShown = false;
        acceptedNotified = false;
      });
      _startStatusPolling();
    }
  }

  Future<void> _cancelRide() async {
    if (activeRideId == null) return;
    final result = await ApiService.cancelRide(
      token: widget.token,
      rideId: activeRideId!,
    );
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(result['message'])),
    );

    if (result['success']) {
      _resetRide();
    }
  }

  void _resetRide() {
    statusTimer?.cancel();
    setState(() {
      activeRideId = null;
      rideStatus = '';
      driverName = null;
      driverPhone = null;
      driverPhoto = null;
      driverRating = null;
      driverLocation = null;
      destinationPoint = null;
      pickupPoint = currentLocation;
      price = null;
      distanceKm = null;
      noteController.clear();
      searchController.clear();
      ratingShown = false;
      acceptedNotified = false;
      selectionMode = 'pickup';
      routePoints = [];
      lastRouteFor = null;
    });
  }

  void _startStatusPolling() {
    statusTimer?.cancel();
    statusTimer = Timer.periodic(const Duration(seconds: 3), (timer) async {
      if (activeRideId == null) return;
      final result = await ApiService.getRideStatus(
        token: widget.token,
        rideId: activeRideId!,
      );
      if (result['success']) {
        final ride = result['data']['ride'];
        setState(() {
          rideStatus = ride['status'];
          price = ride['price'];
          distanceKm = ride['distanceKm'];
          if (ride['driver'] != null) {
            driverName = ride['driver']['name'];
            driverPhone = ride['driver']['phone'];
            driverPhoto = ride['driver']['profilePhoto'];
            final rSum = ride['driver']['ratingSum'] ?? 0;
            final rCount = ride['driver']['ratingCount'] ?? 0;
            driverRating = rCount > 0 ? (rSum / rCount) : null;
            final coords = ride['driver']['location']?['coordinates'];
            if (coords != null && coords.length == 2 && (coords[0] != 0 || coords[1] != 0)) {
              driverLocation = LatLng(coords[1], coords[0]);
            }
          }
        });
        if (ride['status'] == 'accepted' && !acceptedNotified) {
          acceptedNotified = true;
          NotificationService.show('Haydovchi topildi!', '${driverName ?? "Haydovchi"} sizning buyurtmangizni qabul qildi');
        }
        _maybeLoadRoute();
        if (ride['status'] == 'completed') {
          timer.cancel();
          if (!ratingShown) {
            ratingShown = true;
            _askRating();
          }
        }
        if (ride['status'] == 'cancelled') {
          timer.cancel();
        }
      }
    });
  }

  Future<void> _maybeLoadRoute() async {
    if (driverLocation == null || pickupPoint == null) return;
    if (lastRouteFor == driverLocation) return;
    lastRouteFor = driverLocation;
    final points = await RouteService.getRoute(driverLocation!, pickupPoint!);
    if (mounted) {
      setState(() {
        routePoints = points;
      });
    }
  }

  Future<void> _askRating() async {
    final rating = await showRatingDialog(context, driverName ?? 'Haydovchi');
    if (rating != null && activeRideId != null) {
      await ApiService.rateRide(
        token: widget.token,
        rideId: activeRideId!,
        rating: rating,
      );
    }
  }

  void _showDriverProfile() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Haydovchi profili'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 40,
              backgroundColor: Colors.grey[300],
              backgroundImage: _driverImageProvider(),
              child: _driverImageProvider() == null
                  ? const Icon(Icons.local_taxi, size: 40, color: Colors.grey)
                  : null,
            ),
            const SizedBox(height: 12),
            Text(driverName ?? '', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            Text(driverPhone ?? '', style: const TextStyle(color: Colors.grey)),
            const SizedBox(height: 8),
            if (driverRating != null)
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.star, color: Colors.amber),
                  const SizedBox(width: 4),
                  Text(driverRating!.toStringAsFixed(1)),
                ],
              )
            else
              const Text('Hali baholanmagan', style: TextStyle(color: Colors.grey)),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Yopish'),
          ),
        ],
      ),
    );
  }

  Future<void> _showAllDrivers() async {
    final result = await ApiService.getAllDrivers(token: widget.token);
    if (!mounted) return;

    if (!result['success']) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Haydovchilarni yuklashda xato')),
      );
      return;
    }

    final drivers = result['data']['drivers'] as List;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Barcha haydovchilar'),
        content: SizedBox(
          width: 320,
          height: 400,
          child: drivers.isEmpty
              ? const Center(child: Text('Hozircha haydovchilar yo\'q'))
              : ListView.builder(
                  itemCount: drivers.length,
                  itemBuilder: (context, index) {
                    final d = drivers[index];
                    final lastSeen = d['lastSeenAt'];
                    bool isOnline = false;
                    if (lastSeen != null) {
                      final seenTime = DateTime.tryParse(lastSeen);
                      if (seenTime != null) {
                        isOnline = DateTime.now().difference(seenTime).inMinutes < 2;
                      }
                    }
                    return ListTile(
                      leading: CircleAvatar(
                        backgroundColor: isOnline ? Colors.green : Colors.grey,
                        child: const Icon(Icons.local_taxi, color: Colors.white, size: 18),
                      ),
                      title: Text(d['name'] ?? ''),
                      subtitle: Text(
                        '${d['phone'] ?? ''}\nMashina: ${d['carNumber'] ?? 'kiritilmagan'}',
                      ),
                      isThreeLine: true,
                      trailing: Text(
                        isOnline ? 'Online' : 'Offline',
                        style: TextStyle(color: isOnline ? Colors.green : Colors.grey, fontSize: 12),
                      ),
                    );
                  },
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Yopish'),
          ),
        ],
      ),
    );
  }

  ImageProvider? _driverImageProvider() {
    if (driverPhoto == null || driverPhoto!.isEmpty) return null;
    try {
      final base64Data = driverPhoto!.split(',').last;
      return MemoryImage(base64Decode(base64Data));
    } catch (e) {
      return null;
    }
  }

  String _statusText(String status) {
    switch (status) {
      case 'pending':
        return 'Haydovchi qidirilmoqda...';
      case 'accepted':
        return 'Haydovchi topildi, yo\'lda!';
      case 'ongoing':
        return 'Safar davom etmoqda';
      case 'completed':
        return 'Safar yakunlandi';
      case 'cancelled':
        return 'Bekor qilindi';
      default:
        return status;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Yo\'lovchi paneli'),
        backgroundColor: Colors.amber,
        automaticallyImplyLeading: false,
        actions: [
          IconButton(
            icon: const Icon(Icons.local_taxi),
            tooltip: 'Barcha haydovchilar',
            onPressed: _showAllDrivers,
          ),
          IconButton(
            icon: const Icon(Icons.person),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => ProfileScreen(token: widget.token)),
              );
            },
          ),
        ],
      ),
      body: loadingLocation
          ? const Center(child: CircularProgressIndicator())
          : errorMessage != null
              ? Center(child: Text(errorMessage!))
              : Stack(
                  children: [
                    FlutterMap(
                      mapController: mapController,
                      options: MapOptions(
                        initialCenter: currentLocation!,
                        initialZoom: 15,
                        onTap: activeRideId == null
                            ? (tapPosition, point) {
                                setState(() {
                                  if (selectionMode == 'pickup') {
                                    pickupPoint = point;
                                  } else {
                                    destinationPoint = point;
                                  }
                                });
                              }
                            : null,
                      ),
                      children: [
                        TileLayer(
                          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                          userAgentPackageName: 'com.example.taxi_app',
                        ),
                        if (routePoints.isNotEmpty)
                          PolylineLayer(
                            polylines: [
                              Polyline(
                                points: routePoints,
                                strokeWidth: 4,
                                color: Colors.blue,
                              ),
                            ],
                          ),
                        MarkerLayer(
                          markers: [
                            if (pickupPoint != null)
                              Marker(
                                point: pickupPoint!,
                                width: 50,
                                height: 50,
                                child: const Icon(Icons.person_pin_circle, color: Colors.red, size: 40),
                              ),
                            if (destinationPoint != null)
                              Marker(
                                point: destinationPoint!,
                                width: 50,
                                height: 50,
                                child: const Icon(Icons.flag, color: Colors.green, size: 36),
                              ),
                            if (driverLocation != null)
                              Marker(
                                point: driverLocation!,
                                width: 54,
                                height: 54,
                                child: GestureDetector(
                                  onTap: _showDriverProfile,
                                  child: CircleAvatar(
                                    radius: 22,
                                    backgroundColor: Colors.blue,
                                    backgroundImage: _driverImageProvider(),
                                    child: _driverImageProvider() == null
                                        ? const Icon(Icons.local_taxi, color: Colors.white, size: 22)
                                        : null,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                    if (activeRideId == null)
                      Positioned(
                        top: 10,
                        left: 10,
                        right: 10,
                        child: Column(
                          children: [
                            Card(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: TextField(
                                        controller: searchController,
                                        decoration: const InputDecoration(
                                          hintText: 'Manzil qidirish...',
                                          border: InputBorder.none,
                                          prefixIcon: Icon(Icons.search),
                                        ),
                                        onSubmitted: (_) => _searchAddress(),
                                      ),
                                    ),
                                    searching
                                        ? const Padding(
                                            padding: EdgeInsets.all(8.0),
                                            child: SizedBox(
                                              width: 20,
                                              height: 20,
                                              child: CircularProgressIndicator(strokeWidth: 2),
                                            ),
                                          )
                                        : IconButton(
                                            icon: const Icon(Icons.send),
                                            onPressed: _searchAddress,
                                          ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: ChoiceChip(
                                    label: const Text('Qayerdan'),
                                    selected: selectionMode == 'pickup',
                                    selectedColor: Colors.amber,
                                    onSelected: (_) {
                                      setState(() => selectionMode = 'pickup');
                                    },
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: ChoiceChip(
                                    label: const Text('Qayerga'),
                                    selected: selectionMode == 'destination',
                                    selectedColor: Colors.amber,
                                    onSelected: (_) {
                                      setState(() => selectionMode = 'destination');
                                    },
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    Positioned(
                      right: 10,
                      bottom: activeRideId == null ? 220 : 20,
                      child: FloatingActionButton(
                        mini: true,
                        backgroundColor: Colors.white,
                        onPressed: _goToMyLocation,
                        child: const Icon(Icons.my_location, color: Colors.black),
                      ),
                    ),
                    Positioned(
                      bottom: 0,
                      left: 0,
                      right: 0,
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                          boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 10)],
                        ),
                        child: activeRideId == null
                            ? Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Row(
                                    children: [
                                      const Icon(Icons.circle, color: Colors.red, size: 12),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          pickupPoint != null
                                              ? 'Qayerdan: ${pickupPoint!.latitude.toStringAsFixed(4)}, ${pickupPoint!.longitude.toStringAsFixed(4)}'
                                              : 'Qayerdan: tanlanmagan',
                                          style: const TextStyle(fontSize: 13),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      const Icon(Icons.flag, color: Colors.green, size: 14),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          destinationPoint != null
                                              ? 'Qayerga: ${destinationPoint!.latitude.toStringAsFixed(4)}, ${destinationPoint!.longitude.toStringAsFixed(4)}'
                                              : 'Qayerga: tanlanmagan',
                                          style: const TextStyle(fontSize: 13),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  TextField(
                                    controller: noteController,
                                    decoration: InputDecoration(
                                      labelText: 'Izoh (ixtiyoriy)',
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      prefixIcon: const Icon(Icons.edit_note),
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  ElevatedButton(
                                    onPressed: _requestRide,
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.amber,
                                      minimumSize: const Size(double.infinity, 50),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                    child: const Text(
                                      'Taxi chaqirish',
                                      style: TextStyle(fontSize: 16, color: Colors.black),
                                    ),
                                  ),
                                ],
                              )
                            : Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (rideStatus == 'pending') const CircularProgressIndicator(),
                                  if (rideStatus == 'pending') const SizedBox(height: 12),
                                  Text(
                                    _statusText(rideStatus),
                                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                                  ),
                                  if (distanceKm != null && price != null)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 8),
                                      child: Text(
                                        'Masofa: ${distanceKm!.toStringAsFixed(1)} km   •   Narx: ${price!.toStringAsFixed(0)} so\'m',
                                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                                      ),
                                    ),
                                  if (driverName != null) ...[
                                    const SizedBox(height: 8),
                                    InkWell(
                                      onTap: _showDriverProfile,
                                      child: Row(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          CircleAvatar(
                                            radius: 14,
                                            backgroundColor: Colors.amber,
                                            backgroundImage: _driverImageProvider(),
                                            child: _driverImageProvider() == null
                                                ? const Icon(Icons.person, size: 16, color: Colors.black)
                                                : null,
                                          ),
                                          const SizedBox(width: 6),
                                          Text('Haydovchi: $driverName', style: const TextStyle(fontSize: 15)),
                                        ],
                                      ),
                                    ),
                                    if (driverPhone != null)
                                      Padding(
                                        padding: const EdgeInsets.only(top: 4),
                                        child: Text(
                                          'Tel: $driverPhone',
                                          style: const TextStyle(fontSize: 14, color: Colors.grey),
                                        ),
                                      ),
                                  ],
                                  const SizedBox(height: 12),
                                  if (rideStatus == 'completed' || rideStatus == 'cancelled')
                                    ElevatedButton(
                                      onPressed: _resetRide,
                                      child: const Text('Yangi buyurtma'),
                                    )
                                  else
                                    OutlinedButton(
                                      onPressed: _cancelRide,
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: Colors.red,
                                        minimumSize: const Size(double.infinity, 45),
                                      ),
                                      child: const Text('Bekor qilish'),
                                    ),
                                ],
                              ),
                      ),
                    ),
                  ],
                ),
    );
  }
}
