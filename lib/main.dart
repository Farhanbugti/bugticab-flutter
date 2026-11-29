import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Firebase.initializeApp();
  } catch (e) {
    debugPrint("Firebase init error: $e");
  }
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
        scaffoldBackgroundColor: const Color(0xFFF8F9FA),
        useMaterial3: true,
      ),
      home: const AuthScreen(),
    );
  }
}

// ==========================================
// 1. AUTH SCREEN (SIGN IN / SIGN UP / RECOVERY)
// ==========================================
class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  bool isLogin = true;
  String selectedRole = 'Sawari'; // 'Sawari' or 'Driver'
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  bool isLoading = false;

  Future<void> _submitAuth() async {
    final phone = _phoneController.text.trim();
    final password = _passwordController.text.trim();
    final name = _nameController.text.trim();

    if (phone.isEmpty || password.isEmpty || (!isLogin && name.isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tamam khane pur karein!')),
      );
      return;
    }

    setState(() => isLoading = true);

    try {
      final usersRef = FirebaseFirestore.instance.collection('users');
      if (isLogin) {
        final doc = await usersRef.doc(phone).get();
        if (doc.exists && doc.data()?['password'] == password) {
          if (!mounted) return;
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (_) => HomeMapScreen(
                userName: doc.data()?['name'] ?? 'User',
                userPhone: phone,
                role: doc.data()?['role'] ?? 'Sawari',
              ),
            ),
          );
        } else {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Phone number ya password ghalat hai!')),
          );
        }
      } else {
        await usersRef.doc(phone).set({
          'name': name,
          'phone': phone,
          'password': password,
          'role': selectedRole,
          'createdAt': FieldValue.serverTimestamp(),
        });
        if (!mounted) return;
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => HomeMapScreen(
              userName: name,
              userPhone: phone,
              role: selectedRole,
            ),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Internet/Firebase masla: $e')),
      );
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  void _recoverPassword() {
    final phone = _phoneController.text.trim();
    if (phone.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pehle apna phone number likhein!')),
      );
      return;
    }
    FirebaseFirestore.instance.collection('users').doc(phone).get().then((doc) {
      if (!mounted) return;
      if (doc.exists) {
        showDialog(
          context: context,
          builder: (_) => AlertDialog(
            title: const Text('Password Recovery'),
            content: Text('Aapka password hai: ${doc.data()?['password']}'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Theek hai'),
              ),
            ],
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Yeh phone number registered nahi hai.')),
        );
      }
    });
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
                style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold),
              ),
              const Text(
                'Apni Sawari, Apna Kiraya',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey),
              ),
              const SizedBox(height: 30),
              if (!isLogin) ...[
                Row(
                  children: [
                    Expanded(
                      child: ChoiceChip(
                        label: const Center(child: Text('Sawari')),
                        selected: selectedRole == 'Sawari',
                        selectedColor: Colors.amber,
                        onSelected: (_) => setState(() => selectedRole = 'Sawari'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ChoiceChip(
                        label: const Center(child: Text('Driver')),
                        selected: selectedRole == 'Driver',
                        selectedColor: Colors.amber,
                        onSelected: (_) => setState(() => selectedRole = 'Driver'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _nameController,
                  decoration: const InputDecoration(
                    labelText: 'Poora Naam',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.person),
                  ),
                ),
                const SizedBox(height: 16),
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
              const SizedBox(height: 16),
              TextField(
                controller: _passwordController,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Password',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.lock),
                ),
              ),
              if (isLogin)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: _recoverPassword,
                    child: const Text('Password bhool gaye?'),
                  ),
                ),
              const SizedBox(height: 20),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.amber,
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                onPressed: isLoading ? null : _submitAuth,
                child: isLoading
                    ? const CircularProgressIndicator(color: Colors.black)
                    : Text(
                        isLogin ? 'Sign In' : 'Account Banayein',
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                      ),
              ),
              TextButton(
                onPressed: () => setState(() => isLogin = !isLogin),
                child: Text(
                  isLogin
                      ? 'Naya account banana hai? Sign Up karein'
                      : 'Pehle se account hai? Sign In karein',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ==========================================
// 2. HOME MAP SCREEN (OFFLINE GPS + LIVE RIDES)
// ==========================================
class HomeMapScreen extends StatefulWidget {
  final String userName;
  final String userPhone;
  final String role;

  const HomeMapScreen({
    super.key,
    required this.userName,
    required this.userPhone,
    required this.role,
  });

  @override
  State<HomeMapScreen> createState() => _HomeMapScreenState();
}

class _HomeMapScreenState extends State<HomeMapScreen> {
  final MapController _mapController = MapController();
  // Default location: Sui, Balochistan
  LatLng _currentPosition = const LatLng(28.6453, 69.1836);
  bool _gpsLocked = false;
  StreamSubscription<Position>? _positionStream;

  final _pickupController = TextEditingController();
  final _dropController = TextEditingController();
  final _fareController = TextEditingController();

  String? _activeRideId;
  bool _hasAlertedPassenger = false;
  List<LatLng> _routePoints = [];

  @override
  void initState() {
    super.initState();
    _startOfflineCapableGPS();
  }

  @override
  void dispose() {
    _positionStream?.cancel();
    super.dispose();
  }

  // OFFLINE SATELLITE GPS TRACKER
  Future<void> _startOfflineCapableGPS() async {
    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.deniedForever ||
        permission == LocationPermission.denied) {
      return;
    }

    // Direct hardware satellite GPS settings (works without internet)
    final LocationSettings locationSettings = AndroidSettings(
      accuracy: LocationAccuracy.bestForNavigation,
      distanceFilter: 5,
      forceLocationManager: true,
    );

    _positionStream = Geolocator.getPositionStream(
      locationSettings: locationSettings,
    ).listen((Position pos) {
      if (!mounted) return;
      setState(() {
        _currentPosition = LatLng(pos.latitude, pos.longitude);
        _gpsLocked = true;
      });
      _mapController.move(_currentPosition, 15.5);

      // Agar Driver ki ride chal rahi hai toh location sync karein (offline hone par crash nahi hoga)
      if (widget.role == 'Driver' && _activeRideId != null) {
        FirebaseFirestore.instance.collection('rides').doc(_activeRideId).update({
          'driverLat': pos.latitude,
          'driverLng': pos.longitude,
        }).catchError((_) {});
      }
    });
  }

  // OSRM Route Line Generator (Driver -> Passenger Pickup)
  Future<void> _fetchRoute(LatLng start, LatLng end) async {
    try {
      final url = Uri.parse(
        'https://router.project-osrm.org/route/v1/driving/${start.longitude},${start.latitude};${end.longitude},${end.latitude}?overview=full&geometries=geojson',
      );
      final response = await http.get(url);
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final coords = data['routes'][0]['geometry']['coordinates'] as List;
        setState(() {
          _routePoints = coords
              .map((c) => LatLng((c[1] as num).toDouble(), (c[0] as num).toDouble()))
              .toList();
        });
      }
    } catch (_) {
      // Offline hone par seedhi line dikha dega
      setState(() {
        _routePoints = [start, end];
      });
    }
  }

  // Ringing & Vibration Alert for Passenger
  Future<void> _triggerRingAlert() async {
    for (int i = 0; i < 4; i++) {
      await HapticFeedback.vibrate();
      await SystemSound.play(SystemSoundType.alert);
      await Future.delayed(const Duration(milliseconds: 600));
    }
  }

  // Sawari: Book Ride
  Future<void> _requestRide() async {
    if (_pickupController.text.isEmpty ||
        _dropController.text.isEmpty ||
        _fareController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pickup, Drop aur Kiraya (PKR) likhein!')),
      );
      return;
    }

    final docRef = await FirebaseFirestore.instance.collection('rides').add({
      'passengerName': widget.userName,
      'passengerPhone': widget.userPhone,
      'pickup': _pickupController.text.trim(),
      'drop': _dropController.text.trim(),
      'fare': _fareController.text.trim(),
      'pickupLat': _currentPosition.latitude,
      'pickupLng': _currentPosition.longitude,
      'status': 'pending',
      'createdAt': FieldValue.serverTimestamp(),
    });

    setState(() {
      _activeRideId = docRef.id;
      _hasAlertedPassenger = false;
    });
  }

  // Driver: Accept Ride
  Future<void> _acceptRide(String rideId, double pLat, double pLng) async {
    await FirebaseFirestore.instance.collection('rides').doc(rideId).update({
      'status': 'accepted',
      'driverName': widget.userName,
      'driverPhone': widget.userPhone,
      'driverLat': _currentPosition.latitude,
      'driverLng': _currentPosition.longitude,
    });

    setState(() {
      _activeRideId = rideId;
    });

    await _fetchRoute(_currentPosition, LatLng(pLat, pLng));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.amber,
        title: Text('BugtiCab (${widget.role})'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Chip(
              avatar: Icon(
                Icons.gps_fixed,
                size: 16,
                color: _gpsLocked ? Colors.green : Colors.orange,
              ),
              label: Text(
                _gpsLocked ? 'GPS Active' : 'Searching GPS...',
                style: const TextStyle(fontSize: 12),
              ),
            ),
          ),
        ],
      ),
      body: Stack(
        children: [
          // LIVE + OFFLINE CACHED OPENSTREETMAP
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: _currentPosition,
              initialZoom: 15.0,
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.farhanbugti.bugticab',
              ),
              if (_routePoints.isNotEmpty)
                PolylineLayer(
                  polylines: [
                    Polyline(
                      points: _routePoints,
                      strokeWidth: 5.0,
                      color: Colors.blue,
                    ),
                  ],
                ),
              MarkerLayer(
                markers: [
                  Marker(
                    point: _currentPosition,
                    width: 50,
                    height: 50,
                    child: const Icon(
                      Icons.my_location,
                      color: Colors.blue,
                      size: 36,
                    ),
                  ),
                ],
              ),
            ],
          ),

          // BOTTOM PANEL (SAWARI vs DRIVER)
          Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 10)],
              ),
              child: widget.role == 'Sawari'
                  ? _buildPassengerPanel()
                  : _buildDriverPanel(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPassengerPanel() {
    if (_activeRideId != null) {
      return StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance
            .collection('rides')
            .doc(_activeRideId)
            .snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) return const CircularProgressIndicator();
          final data = snapshot.data!.data() as Map<String, dynamic>?;
          if (data == null) return const Text('Ride khatam ho gayi.');

          final status = data['status'];
          if (status == 'accepted' && !_hasAlertedPassenger) {
            _hasAlertedPassenger = true;
            _triggerRingAlert();
          }

          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                status == 'pending'
                    ? 'Driver dhoonda ja raha hai... (PKR ${data['fare']})'
                    : 'Driver Aa Raha Hai! (${data['driverName']} - ${data['driverPhone']})',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 10),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                onPressed: () {
                  FirebaseFirestore.instance
                      .collection('rides')
                      .doc(_activeRideId)
                      .delete();
                  setState(() {
                    _activeRideId = null;
                    _routePoints = [];
                  });
                },
                child: const Text('Ride Cancel Karein', style: TextStyle(color: Colors.white)),
              ),
            ],
          );
        },
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          controller: _pickupController,
          decoration: const InputDecoration(
            hintText: 'Kahan se uthana hai? (Pickup)',
            prefixIcon: Icon(Icons.trip_origin, color: Colors.green),
            isDense: true,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _dropController,
          decoration: const InputDecoration(
            hintText: 'Kahan jana hai? (Drop)',
            prefixIcon: Icon(Icons.location_on, color: Colors.red),
            isDense: true,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _fareController,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            hintText: 'Apna Kiraya likhein (PKR)',
            prefixIcon: Icon(Icons.payments, color: Colors.amber),
            isDense: true,
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.amber,
              foregroundColor: Colors.black,
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            onPressed: _requestRide,
            child: const Text('Sawari Book Karein', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ),
      ],
    );
  }

  Widget _buildDriverPanel() {
    return SizedBox(
      height: 210,
      child: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('rides')
            .where('status', isEqualTo: 'pending')
            .snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          final rides = snapshot.data!.docs;
          if (rides.isEmpty) {
            return const Center(child: Text('Abhi koi nayi sawari nahi hai...'));
          }

          return ListView.builder(
            itemCount: rides.length,
            itemBuilder: (context, index) {
              final ride = rides[index];
              final data = ride.data() as Map<String, dynamic>;
              return Card(
                child: ListTile(
                  title: Text('${data['pickup']} ➔ ${data['drop']}'),
                  subtitle: Text('${data['passengerName']} • PKR ${data['fare']}'),
                  trailing: ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
                    onPressed: () => _acceptRide(
                      ride.id,
                      (data['pickupLat'] as num).toDouble(),
                      (data['pickupLng'] as num).toDouble(),
                    ),
                    child: const Text('Accept', style: TextStyle(color: Colors.white)),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
