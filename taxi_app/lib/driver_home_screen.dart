import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';
import 'dart:async';
import 'api_service.dart';
import 'profile_screen.dart';
import 'route_service.dart';
import 'notification_service.dart';

class DriverHomeScreen extends StatefulWidget {
  final String name;
  final String token;

  const DriverHomeScreen({super.key, required this.name, required this.token});

  @override
  State<DriverHomeScreen> createState() => _DriverHomeScreenState();
}

class _DriverHomeScreenState extends State<DriverHomeScreen> {
  LatLng? currentLocation;
  bool loadingLocation = true;
  String? locationError;

  List<dynamic> pendingRides = [];
  Map<String, dynamic>? activeRide;
  Timer? refreshTimer;
  Timer? locationTimer;
  bool loadingRides = true;
  bool panelExpanded = false;
  int previousPendingCount = 0;
  List<LatLng> routeToRider = [];
  List<LatLng> routeToDestination = [];

  @override
  void initState() {
    super.initState();
    _getCurrentLocation();

    refreshTimer = Timer.periodic(const Duration(seconds: 4), (timer) {
      if (activeRide == null) {
        _loadPendingRides();
      }
    });

    locationTimer = Timer.periodic(const Duration(seconds: 6), (timer) {
      _updateLocationOnServer();
    });
  }

  @override
  void dispose() {
    refreshTimer?.cancel();
    locationTimer?.cancel();
    super.dispose();
  }

  Future<void> _getCurrentLocation() async {
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        setState(() {
          locationError = 'Joylashuv xizmati o\'chirilgan';
          loadingLocation = false;
        });
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          setState(() {
            locationError = 'Joylashuvga ruxsat berilmadi';
            loadingLocation = false;
          });
          return;
        }
      }

      Position position = await Geolocator.getCurrentPosition();
      setState(() {
        currentLocation = LatLng(position.latitude, position.longitude);
        loadingLocation = false;
      });

      _updateLocationOnServer();
      _loadPendingRides();
    } catch (e) {
      setState(() {
        locationError = 'Xato: $e';
        loadingLocation = false;
      });
    }
  }

  Future<void> _updateLocationOnServer() async {
    try {
      Position position = await Geolocator.getCurrentPosition();
      if (mounted) {
        setState(() {
          currentLocation = LatLng(position.latitude, position.longitude);
        });
      }
      await ApiService.updateLocation(
        token: widget.token,
        lat: position.latitude,
        lng: position.longitude,
      );
    } catch (e) {
      // jim o'tkazamiz
    }
  }

  Future<void> _loadPendingRides() async {
    final result = await ApiService.getPendingRides(
      token: widget.token,
      lat: currentLocation?.latitude,
      lng: currentLocation?.longitude,
    );
    if (!mounted) return;
    if (result['success']) {
      final newRides = result['data']['rides'] as List;

      if (previousPendingCount == 0 && newRides.isNotEmpty) {
        NotificationService.show('Yangi buyurtma!', 'Sizga yaqin joyda yangi taxi buyurtmasi bor');
        setState(() => panelExpanded = true);
      }
      previousPendingCount = newRides.length;

      setState(() {
        pendingRides = newRides;
        loadingRides = false;
      });
    } else {
      setState(() => loadingRides = false);
    }
  }

  Future<void> _acceptRide(String rideId) async {
    final result = await ApiService.acceptRide(token: widget.token, rideId: rideId);
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(result['message'])),
    );

    if (result['success']) {
      setState(() {
        activeRide = result['data']['ride'];
        pendingRides = [];
        previousPendingCount = 0;
        panelExpanded = false;
      });
      _loadRoute();
    }
  }

  Future<void> _loadRoute() async {
    if (activeRide == null || currentLocation == null) return;
    final pickup = LatLng(
      activeRide!['pickupLocation']['lat'],
      activeRide!['pickupLocation']['lng'],
    );
    final dest = LatLng(
      activeRide!['destinationLocation']['lat'],
      activeRide!['destinationLocation']['lng'],
    );
    final toRider = await RouteService.getRoute(currentLocation!, pickup);
    final toDest = await RouteService.getRoute(pickup, dest);
    if (mounted) {
      setState(() {
        routeToRider = toRider;
        routeToDestination = toDest;
      });
    }
  }

  Future<void> _completeRide() async {
    if (activeRide == null) return;
    final result = await ApiService.completeRide(
      token: widget.token,
      rideId: activeRide!['_id'],
    );
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(result['message'])),
    );

    if (result['success']) {
      setState(() {
        activeRide = null;
        routeToRider = [];
        routeToDestination = [];
      });
      _loadPendingRides();
    }
  }

  Future<void> _cancelRide() async {
    if (activeRide == null) return;
    final result = await ApiService.cancelRide(
      token: widget.token,
      rideId: activeRide!['_id'],
    );
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(result['message'])),
    );

    if (result['success']) {
      setState(() {
        activeRide = null;
        routeToRider = [];
        routeToDestination = [];
      });
      _loadPendingRides();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Haydovchi paneli'),
        backgroundColor: Colors.amber,
        automaticallyImplyLeading: false,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: activeRide == null ? _loadPendingRides : null,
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
          : locationError != null
              ? Center(child: Text(locationError!))
              : Stack(
                  children: [
                    FlutterMap(
                      options: MapOptions(
                        initialCenter: currentLocation!,
                        initialZoom: 15,
                      ),
                      children: [
                        TileLayer(
                          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                          userAgentPackageName: 'com.example.taxi_app',
                        ),
                        if (activeRide != null)
                          PolylineLayer(
                            polylines: [
                              if (routeToRider.isNotEmpty)
                                Polyline(
                                  points: routeToRider,
                                  strokeWidth: 4,
                                  color: Colors.blue,
                                ),
                              if (routeToDestination.isNotEmpty)
                                Polyline(
                                  points: routeToDestination,
                                  strokeWidth: 4,
                                  color: Colors.green,
                                ),
                            ],
                          ),
                        MarkerLayer(
                          markers: [
                            Marker(
                              point: currentLocation!,
                              width: 50,
                              height: 50,
                              child: const Icon(Icons.local_taxi, color: Colors.red, size: 36),
                            ),
                            if (activeRide != null)
                              Marker(
                                point: LatLng(
                                  activeRide!['pickupLocation']['lat'],
                                  activeRide!['pickupLocation']['lng'],
                                ),
                                width: 50,
                                height: 50,
                                child: const Icon(Icons.person_pin_circle, color: Colors.green, size: 40),
                              ),
                            if (activeRide != null)
                              Marker(
                                point: LatLng(
                                  activeRide!['destinationLocation']['lat'],
                                  activeRide!['destinationLocation']['lng'],
                                ),
                                width: 50,
                                height: 50,
                                child: const Icon(Icons.flag, color: Colors.red, size: 36),
                              ),
                          ],
                        ),
                      ],
                    ),
                    if (activeRide != null)
                      Positioned(
                        bottom: 0,
                        left: 0,
                        right: 0,
                        child: _buildActiveRideCard(),
                      ),
                    if (activeRide == null)
                      Positioned(
                        bottom: 0,
                        left: 0,
                        right: 0,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 300),
                          height: panelExpanded
                              ? MediaQuery.of(context).size.height * 0.5
                              : 70,
                          decoration: const BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                            boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 10)],
                          ),
                          child: Column(
                            children: [
                              InkWell(
                                onTap: () {
                                  setState(() => panelExpanded = !panelExpanded);
                                },
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        panelExpanded ? Icons.keyboard_arrow_down : Icons.keyboard_arrow_up,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        'Buyurtmalar (${pendingRides.length})',
                                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              if (panelExpanded)
                                Expanded(
                                  child: loadingRides
                                      ? const Center(child: CircularProgressIndicator())
                                      : pendingRides.isEmpty
                                          ? const Center(child: Text('Hozircha buyurtmalar yo\'q'))
                                          : ListView.builder(
                                              padding: const EdgeInsets.symmetric(horizontal: 12),
                                              itemCount: pendingRides.length,
                                              itemBuilder: (context, index) {
                                                final ride = pendingRides[index];
                                                final isNearest = index == 0 && pendingRides.length > 1;
                                                return Card(
                                                  margin: const EdgeInsets.only(bottom: 10),
                                                  color: isNearest ? Colors.amber[50] : null,
                                                  child: ListTile(
                                                    leading: Icon(
                                                      Icons.location_on,
                                                      color: isNearest ? Colors.red : Colors.amber,
                                                    ),
                                                    title: Text(
                                                      ride['pickupText'] != null && ride['pickupText'] != ''
                                                          ? ride['pickupText']
                                                          : 'Manzil noma\'lum',
                                                      maxLines: 1,
                                                      overflow: TextOverflow.ellipsis,
                                                      style: TextStyle(
                                                        fontWeight: isNearest ? FontWeight.bold : FontWeight.normal,
                                                      ),
                                                    ),
                                                    subtitle: Text(
                                                      '${ride['distanceKm']} km   •   ${ride['price']} so\'m'
                                                      '${ride['distanceToDriver'] != null ? '\nSizgacha: ${ride['distanceToDriver']} km${isNearest ? ' (Eng yaqin)' : ''}' : ''}',
                                                    ),
                                                    isThreeLine: true,
                                                    trailing: ElevatedButton(
                                                      onPressed: () => _acceptRide(ride['_id']),
                                                      style: ElevatedButton.styleFrom(backgroundColor: Colors.amber),
                                                      child: const Text('Qabul qilish', style: TextStyle(color: Colors.black)),
                                                    ),
                                                  ),
                                                );
                                              },
                                            ),
                                ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
    );
  }

  Widget _buildActiveRideCard() {
    final rider = activeRide!['rider'];
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 10)],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (rider != null)
            Row(
              children: [
                CircleAvatar(
                  radius: 24,
                  backgroundColor: Colors.grey[300],
                  child: const Icon(Icons.person, color: Colors.grey),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(rider['name'], style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                      Text(rider['phone'], style: const TextStyle(color: Colors.grey, fontSize: 13)),
                    ],
                  ),
                ),
              ],
            ),
          const SizedBox(height: 12),
          Text(
            'Manzil: ${activeRide!['pickupText'] ?? ''}',
            style: const TextStyle(fontSize: 14),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 8),
          Text(
            'Masofa: ${activeRide!['distanceKm']} km   •   Narx: ${activeRide!['price']} so\'m',
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: _completeRide,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green,
              minimumSize: const Size(double.infinity, 48),
            ),
            child: const Text('Safarni yakunlash', style: TextStyle(color: Colors.white, fontSize: 16)),
          ),
          const SizedBox(height: 10),
          OutlinedButton(
            onPressed: _cancelRide,
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.red,
              minimumSize: const Size(double.infinity, 48),
            ),
            child: const Text('Bekor qilish', style: TextStyle(fontSize: 16)),
          ),
        ],
      ),
    );
  }
}
