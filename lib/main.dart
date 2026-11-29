import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:audioplayers/audioplayers.dart';
import 'package:vibration/vibration.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  runApp(const BugtiCabApp());
}

class BugtiCabApp extends StatelessWidget {
  const BugtiCabApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'BugtiCab',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primarySwatch: Colors.amber,
        scaffoldBackgroundColor: const Color(0xFF121212),
        brightness: Brightness.dark,
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF1E1E1E),
          foregroundColor: Colors.amber,
        ),
      ),
      home: StreamBuilder<User?>(
        stream: FirebaseAuth.instance.authStateChanges(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Scaffold(
              body: Center(child: CircularProgressIndicator(color: Colors.amber)),
            );
          }
          if (snapshot.hasData && snapshot.data != null) {
            return RoleRouter(uid: snapshot.data!.uid);
          }
          return const AuthScreen();
        },
      ),
    );
  }
}

class RoleRouter extends StatelessWidget {
  final String uid;
  const RoleRouter({super.key, required this.uid});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<DocumentSnapshot>(
      future: FirebaseFirestore.instance.collection('users').doc(uid).get(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator(color: Colors.amber)),
          );
        }
        final data = snapshot.data!.data() as Map<String, dynamic>?;
        final role = data?['role'] ?? 'sawari';
        if (role == 'driver') {
          return DriverHomeScreen(userData: data ?? {});
        }
        return SawariHomeScreen(userData: data ?? {});
      },
    );
  }
}

// ==================== AUTH SCREEN (LOGIN & SIGNUP) ====================
class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  bool isLogin = true;
  String selectedRole = 'sawari';
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final _carController = TextEditingController();
  bool isLoading = false;

  String _phoneToEmail(String phone) {
    final clean = phone.replaceAll(RegExp(r'\D'), '');
    return '$clean@bugticab.app';
  }

  Future<void> _submit() async {
    final phone = _phoneController.text.trim();
    final password = _passwordController.text.trim();
    final name = _nameController.text.trim();
    final car = _carController.text.trim();

    if (phone.isEmpty || password.length < 6) {
      _showMsg('Phone number aur kam az kam 6 hindson ka password likhein');
      return;
    }

    setState(() => isLoading = true);
    try {
      final email = _phoneToEmail(phone);
      if (isLogin) {
        await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: email,
          password: password,
        );
      } else {
        if (name.isEmpty) {
          _showMsg('Apna naam likhein');
          setState(() => isLoading = false);
          return;
        }
        final cred = await FirebaseAuth.instance.createUserWithEmailAndPassword(
          email: email,
          password: password,
        );
        await FirebaseFirestore.instance
            .collection('users')
            .doc(cred.user!.uid)
            .set({
          'name': name,
          'phone': phone,
          'role': selectedRole,
          'car': selectedRole == 'driver' ? (car.isEmpty ? 'Taxi Car' : car) : '',
          'createdAt': FieldValue.serverTimestamp(),
        });
      }
    } on FirebaseAuthException catch (e) {
      _showMsg(e.message ?? 'Authentication error');
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  void _showMsg(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 30),
              const Icon(Icons.local_taxi, size: 72, color: Colors.amber),
              const SizedBox(height: 12),
              const Text(
                'BugtiCab',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.bold,
                  color: Colors.amber,
                ),
              ),
              const SizedBox(height: 30),
              if (!isLogin) ...[
                Row(
                  children: [
                    Expanded(
                      child: ChoiceChip(
                        label: const Center(child: Text('Sawari')),
                        selected: selectedRole == 'sawari',
                        selectedColor: Colors.amber,
                        labelStyle: TextStyle(
                          color: selectedRole == 'sawari' ? Colors.black : Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                        onSelected: (_) => setState(() => selectedRole = 'sawari'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ChoiceChip(
                        label: const Center(child: Text('Taxi Driver')),
                        selected: selectedRole == 'driver',
                        selectedColor: Colors.amber,
                        labelStyle: TextStyle(
                          color: selectedRole == 'driver' ? Colors.black : Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                        onSelected: (_) => setState(() => selectedRole = 'driver'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _nameController,
                  decoration: const InputDecoration(
                    labelText: 'Mukammal Naam',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.person),
                  ),
                ),
                const SizedBox(height: 14),
                if (selectedRole == 'driver') ...[
                  TextField(
                    controller: _carController,
                    decoration: const InputDecoration(
                      labelText: 'Gaadi ka Model aur Number (e.g. Mehran ABC-123)',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.directions_car),
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
              ],
              TextField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Mobile Number (03xx...)',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.phone),
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _passwordController,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Password',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.lock),
                ),
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.amber,
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                onPressed: isLoading ? null : _submit,
                child: isLoading
                    ? const CircularProgressIndicator(color: Colors.black)
                    : Text(
                        isLogin ? 'Sign In' : 'Create Account',
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                      ),
              ),
              TextButton(
                onPressed: () => setState(() => isLogin = !isLogin),
                child: Text(
                  isLogin
                      ? 'Naya account banayein (Sign Up)'
                      : 'Pehle se account hai? Sign In karein',
                  style: const TextStyle(color: Colors.amber),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ==================== SAWARI HOME SCREEN ====================
class SawariHomeScreen extends StatefulWidget {
  final Map<String, dynamic> userData;
  const SawariHomeScreen({super.key, required this.userData});

  @override
  State<SawariHomeScreen> createState() => _SawariHomeScreenState();
}

class _SawariHomeScreenState extends State<SawariHomeScreen> {
  final MapController _mapController = MapController();
  LatLng _pickupPoint = const LatLng(28.6453, 69.1830); // Default Sui
  LatLng? _dropoffPoint;
  List<LatLng> _routePoints = [];
  bool _selectingDropoff = false;

  final _pickupText = TextEditingController(text: 'Current GPS Location');
  final _dropText = TextEditingController();
  final _fareController = TextEditingController(text: '250');

  String? _activeRideId;
  StreamSubscription<DocumentSnapshot>? _rideSub;
  final AudioPlayer _audioPlayer = AudioPlayer();
  bool _alertShown = false;

  @override
  void initState() {
    super.initState();
    _initLocation();
  }

  @override
  void dispose() {
    _rideSub?.cancel();
    _audioPlayer.dispose();
    super.dispose();
  }

  Future<void> _initLocation() async {
    LocationPermission perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }
    if (perm == LocationPermission.whileInUse || perm == LocationPermission.always) {
      final pos = await Geolocator.getCurrentPosition();
      setState(() {
        _pickupPoint = LatLng(pos.latitude, pos.longitude);
      });
      _mapController.move(_pickupPoint, 15);
    }
  }

  Future<void> _fetchRoute(LatLng start, LatLng end) async {
    final url = Uri.parse(
      'https://router.project-osrm.org/route/v1/driving/${start.longitude},${start.latitude};${end.longitude},${end.latitude}?overview=full&geometries=geojson',
    );
    try {
      final res = await http.get(url);
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        final coords = data['routes'][0]['geometry']['coordinates'] as List<dynamic>;
        setState(() {
          _routePoints = coords
              .map((c) => LatLng((c[1] as num).toDouble(), (c[0] as num).toDouble()))
              .toList();
        });
      }
    } catch (_) {}
  }

  Future<void> _requestRide() async {
    if (_dropoffPoint == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Map par tap kar ke manzil (Drop-off) chunein')),
      );
      return;
    }

    final uid = FirebaseAuth.instance.currentUser!.uid;
    final docRef = await FirebaseFirestore.instance.collection('rides').add({
      'sawariId': uid,
      'sawariName': widget.userData['name'] ?? 'Sawari',
      'sawariPhone': widget.userData['phone'] ?? '',
      'pickupLat': _pickupPoint.latitude,
      'pickupLng': _pickupPoint.longitude,
      'pickupLabel': _pickupText.text,
      'dropLat': _dropoffPoint!.latitude,
      'dropLng': _dropoffPoint!.longitude,
      'dropLabel': _dropText.text.isEmpty ? 'Selected Map Pin' : _dropText.text,
      'fare': int.tryParse(_fareController.text) ?? 250,
      'status': 'pending',
      'createdAt': FieldValue.serverTimestamp(),
    });

    setState(() {
      _activeRideId = docRef.id;
      _alertShown = false;
    });

    _listenToRide(docRef.id);
  }

  void _listenToRide(String rideId) {
    _rideSub?.cancel();
    _rideSub = FirebaseFirestore.instance
        .collection('rides')
        .doc(rideId)
        .snapshots()
        .listen((doc) async {
      if (!doc.exists) return;
      final data = doc.data()!;
      if (data['status'] == 'accepted' && !_alertShown) {
        _alertShown = true;
        _triggerRingingAlert(data);
      }
    });
  }

  Future<void> _triggerRingingAlert(Map<String, dynamic> rideData) async {
    // Ringing sound + vibration
    try {
      if (await Vibration.hasVibrator() ?? false) {
        Vibration.vibrate(pattern: [500, 1000, 500, 1000, 500, 1000]);
      }
      await _audioPlayer.setReleaseMode(ReleaseMode.loop);
      await _audioPlayer.play(
        UrlSource('https://actions.google.com/sounds/v1/alarms/digital_watch_alarm_long.ogg'),
      );
    } catch (_) {}

    if (!mounted) return;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E1E),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Colors.amber, width: 2),
        ),
        title: const Row(
          children: [
            Icon(Icons.notifications_active, color: Colors.amber, size: 30),
            SizedBox(width: 10),
            Text('Ride Accepted!', style: TextStyle(color: Colors.amber)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Driver: ${rideData['driverName'] ?? 'Driver'}',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            Text('Gaadi: ${rideData['driverCar'] ?? 'Taxi'}'),
            Text('Phone: ${rideData['driverPhone'] ?? ''}'),
            const SizedBox(height: 10),
            const Text('Driver aap ke pickup point ki taraf aa raha hai!',
                style: TextStyle(color: Colors.greenAccent)),
          ],
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.amber, foregroundColor: Colors.black),
            onPressed: () {
              _audioPlayer.stop();
              Vibration.cancel();
              Navigator.pop(ctx);
            },
            child: const Text('Theek Hai (Stop Ring)', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  Future<void> _cancelRide() async {
    _audioPlayer.stop();
    Vibration.cancel();
    if (_activeRideId != null) {
      await FirebaseFirestore.instance.collection('rides').doc(_activeRideId).update({
        'status': 'cancelled',
      });
    }
    setState(() {
      _activeRideId = null;
      _alertShown = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('BugtiCab - Sawari'),
        actions: [
          IconButton(
            icon: const Icon(Icons.my_location),
            onPressed: _initLocation,
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () => FirebaseAuth.instance.signOut(),
          ),
        ],
      ),
      body: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: _pickupPoint,
              initialZoom: 15,
              onTap: (tapPos, latLng) {
                setState(() {
                  if (_selectingDropoff) {
                    _dropoffPoint = latLng;
                    _dropText.text =
                        '${latLng.latitude.toStringAsFixed(4)}, ${latLng.longitude.toStringAsFixed(4)}';
                  } else {
                    _pickupPoint = latLng;
                    _pickupText.text =
                        '${latLng.latitude.toStringAsFixed(4)}, ${latLng.longitude.toStringAsFixed(4)}';
                  }
                });
                if (_dropoffPoint != null) {
                  _fetchRoute(_pickupPoint, _dropoffPoint!);
                }
              },
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.bugticab.app',
              ),
              if (_routePoints.isNotEmpty)
                PolylineLayer(
                  polylines: [
                    Polyline(
                      points: _routePoints,
                      strokeWidth: 5.0,
                      color: Colors.amber,
                    ),
                  ],
                ),
              MarkerLayer(
                markers: [
                  Marker(
                    point: _pickupPoint,
                    width: 45,
                    height: 45,
                    child: const Icon(Icons.person_pin_circle, color: Colors.green, size: 42),
                  ),
                  if (_dropoffPoint != null)
                    Marker(
                      point: _dropoffPoint!,
                      width: 45,
                      height: 45,
                      child: const Icon(Icons.location_on, color: Colors.red, size: 42),
                    ),
                ],
              ),
            ],
          ),
          Positioned(
            top: 10,
            left: 12,
            right: 12,
            child: Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: !_selectingDropoff ? Colors.green : Colors.grey[850],
                      foregroundColor: Colors.white,
                    ),
                    icon: const Icon(Icons.trip_origin),
                    label: const Text('1. Tap Pickup'),
                    onPressed: () => setState(() => _selectingDropoff = false),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _selectingDropoff ? Colors.red : Colors.grey[850],
                      foregroundColor: Colors.white,
                    ),
                    icon: const Icon(Icons.flag),
                    label: const Text('2. Tap Manzil'),
                    onPressed: () => setState(() => _selectingDropoff = true),
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: const BoxDecoration(
                color: Color(0xFF1E1E1E),
                borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
              ),
              child: _activeRideId != null
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const CircularProgressIndicator(color: Colors.amber),
                        const SizedBox(height: 10),
                        const Text(
                          'Ride Request Bhej Di Gayi Hai... Driver ka intezar karein',
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 10),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                          onPressed: _cancelRide,
                          child: const Text('Ride Cancel Karein', style: TextStyle(color: Colors.white)),
                        ),
                      ],
                    )
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TextField(
                          controller: _dropText,
                          decoration: const InputDecoration(
                            labelText: 'Manzil (Map par tap karein ya likhein)',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _fareController,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  labelText: 'Apna Kiraya (PKR)',
                                  isDense: true,
                                  border: OutlineInputBorder(),
                                  prefixText: 'Rs. ',
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.amber,
                                foregroundColor: Colors.black,
                                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                              ),
                              onPressed: _requestRide,
                              child: const Text('Find Driver', style: TextStyle(fontWeight: FontWeight.bold)),
                            ),
                          ],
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

// ==================== DRIVER HOME SCREEN ====================
class DriverHomeScreen extends StatefulWidget {
  final Map<String, dynamic> userData;
  const DriverHomeScreen({super.key, required this.userData});

  @override
  State<DriverHomeScreen> createState() => _DriverHomeScreenState();
}

class _DriverHomeScreenState extends State<DriverHomeScreen> {
  final MapController _mapController = MapController();
  LatLng _driverLocation = const LatLng(28.6453, 69.1830);
  LatLng? _sawariPickupPoint;
  List<LatLng> _pickupRoutePoints = [];
  Map<String, dynamic>? _acceptedRide;

  @override
  void initState() {
    super.initState();
    _trackDriverLocation();
  }

  Future<void> _trackDriverLocation() async {
    LocationPermission perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }
    if (perm == LocationPermission.whileInUse || perm == LocationPermission.always) {
      final pos = await Geolocator.getCurrentPosition();
      setState(() {
        _driverLocation = LatLng(pos.latitude, pos.longitude);
      });
      _mapController.move(_driverLocation, 15);
    }
  }

  Future<void> _drawPickupRoute(LatLng driverPos, LatLng sawariPos) async {
    final url = Uri.parse(
      'https://router.project-osrm.org/route/v1/driving/${driverPos.longitude},${driverPos.latitude};${sawariPos.longitude},${sawariPos.latitude}?overview=full&geometries=geojson',
    );
    try {
      final res = await http.get(url);
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        final coords = data['routes'][0]['geometry']['coordinates'] as List<dynamic>;
        setState(() {
          _pickupRoutePoints = coords
              .map((c) => LatLng((c[1] as num).toDouble(), (c[0] as num).toDouble()))
              .toList();
        });
      }
    } catch (_) {}
  }

  Future<void> _acceptRide(String rideId, Map<String, dynamic> rideData) async {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    await FirebaseFirestore.instance.collection('rides').doc(rideId).update({
      'status': 'accepted',
      'driverId': uid,
      'driverName': widget.userData['name'] ?? 'Driver',
      'driverPhone': widget.userData['phone'] ?? '',
      'driverCar': widget.userData['car'] ?? 'Taxi',
      'driverLat': _driverLocation.latitude,
      'driverLng': _driverLocation.longitude,
    });

    final pickup = LatLng(
      (rideData['pickupLat'] as num).toDouble(),
      (rideData['pickupLng'] as num).toDouble(),
    );

    setState(() {
      _acceptedRide = {...rideData, 'id': rideId};
      _sawariPickupPoint = pickup;
    });

    await _drawPickupRoute(_driverLocation, pickup);
    _mapController.move(pickup, 14);
  }

  Future<void> _completeRide() async {
    if (_acceptedRide != null) {
      await FirebaseFirestore.instance
          .collection('rides')
          .doc(_acceptedRide!['id'])
          .update({'status': 'completed'});
    }
    setState(() {
      _acceptedRide = null;
      _sawariPickupPoint = null;
      _pickupRoutePoints = [];
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('BugtiCab - Driver'),
        actions: [
          IconButton(
            icon: const Icon(Icons.my_location),
            onPressed: _trackDriverLocation,
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () => FirebaseAuth.instance.signOut(),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            flex: 3,
            child: FlutterMap(
              mapController: _mapController,
              options: MapOptions(
                initialCenter: _driverLocation,
                initialZoom: 15,
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.bugticab.app',
                ),
                if (_pickupRoutePoints.isNotEmpty)
                  PolylineLayer(
                    polylines: [
                      Polyline(
                        points: _pickupRoutePoints,
                        strokeWidth: 6.0,
                        color: Colors.cyanAccent,
                      ),
                    ],
                  ),
                MarkerLayer(
                  markers: [
                    Marker(
                      point: _driverLocation,
                      width: 45,
                      height: 45,
                      child: const Icon(Icons.local_taxi, color: Colors.amber, size: 42),
                    ),
                    if (_sawariPickupPoint != null)
                      Marker(
                        point: _sawariPickupPoint!,
                        width: 45,
                        height: 45,
                        child: const Icon(Icons.person_pin_circle, color: Colors.greenAccent, size: 45),
                      ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            flex: 2,
            child: Container(
              color: const Color(0xFF1E1E1E),
              padding: const EdgeInsets.all(12),
              child: _acceptedRide != null
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Active Sawari: ${_acceptedRide!['sawariName']} (Rs. ${_acceptedRide!['fare']})',
                          style: const TextStyle(
                              fontSize: 18, fontWeight: FontWeight.bold, color: Colors.amber),
                        ),
                        const SizedBox(height: 6),
                        Text('Phone: ${_acceptedRide!['sawariPhone']}'),
                        Text('Manzil: ${_acceptedRide!['dropLabel']}'),
                        const SizedBox(height: 6),
                        const Text(
                          'Neeli (Cyan) line follow kar ke Sawari ke pickup point par jayein.',
                          style: TextStyle(color: Colors.cyanAccent),
                        ),
                        const Spacer(),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
                          onPressed: _completeRide,
                          child: const Text('Sawari Drop & Ride Complete',
                              style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                        ),
                      ],
                    )
                  : StreamBuilder<QuerySnapshot>(
                      stream: FirebaseFirestore.instance
                          .collection('rides')
                          .where('status', isEqualTo: 'pending')
                          .snapshots(),
                      builder: (context, snapshot) {
                        if (!snapshot.hasData) {
                          return const Center(child: CircularProgressIndicator());
                        }
                        final docs = snapshot.data!.docs;
                        if (docs.isEmpty) {
                          return const Center(
                            child: Text('Abhi koi nayi ride request nahi hai...'),
                          );
                        }
                        return ListView.builder(
                          itemCount: docs.length,
                          itemBuilder: (context, index) {
                            final doc = docs[index];
                            final data = doc.data() as Map<String, dynamic>;
                            return Card(
                              color: Colors.black54,
                              child: ListTile(
                                title: Text(
                                  '${data['sawariName']} - Rs. ${data['fare']}',
                                  style: const TextStyle(
                                      color: Colors.amber, fontWeight: FontWeight.bold),
                                ),
                                subtitle: Text('Manzil: ${data['dropLabel']}'),
                                trailing: ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.green,
                                    foregroundColor: Colors.white,
                                  ),
                                  onPressed: () => _acceptRide(doc.id, data),
                                  child: const Text('Accept'),
                                ),
                              ),
                            );
                          },
                        );
                      },
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
