import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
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
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFFFFB300)),
        scaffoldBackgroundColor: const Color(0xFFF7F8FA),
        useMaterial3: true,
      ),
      home: const AuthScreen(),
    );
  }
}

// =========================================================
// CLEAN MULTI-COLOR GOOGLE 'G' LOGO
// =========================================================
class GoogleLogoIcon extends StatelessWidget {
  final double size;
  const GoogleLogoIcon({super.key, this.size = 24});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(size, size),
      painter: _GoogleLogoPainter(),
    );
  }
}

class _GoogleLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    final double stroke = w * 0.18;
    final Rect rect = Rect.fromLTWH(stroke / 2, stroke / 2, w - stroke, h - stroke);

    final Paint paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;

    paint.color = const Color(0xFFEA4335);
    canvas.drawArc(rect, -2.4, 1.9, false, paint);

    paint.color = const Color(0xFFFBBC05);
    canvas.drawArc(rect, 2.5, 1.4, false, paint);

    paint.color = const Color(0xFF34A853);
    canvas.drawArc(rect, 0.7, 1.8, false, paint);

    paint.color = const Color(0xFF4285F4);
    canvas.drawArc(rect, -0.5, 1.2, false, paint);

    final Paint barPaint = Paint()
      ..color = const Color(0xFF4285F4)
      ..style = PaintingStyle.fill;
    canvas.drawRect(
      Rect.fromLTWH(w * 0.5, h * 0.42, w * 0.46, stroke),
      barPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// =========================================================
// 1. AUTH SCREEN (EMAIL/PASS + PHONE OTP + GMAIL LOGIN)
// =========================================================
class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  String authMethod = 'email'; // 'email' or 'phone'
  bool isSignUp = false;
  bool rememberMe = true;
  bool obscurePassword = true;
  String selectedRole = 'Sawari'; // 'Sawari' or 'Driver'
  bool isLoading = false;

  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  final _phoneController = TextEditingController();
  final _otpController = TextEditingController();
  String? _verificationId;
  bool _otpSent = false;

  void _showMsg(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _goToHome(String name, String contact) async {
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => HomeMapScreen(
          userName: name,
          userContact: contact,
          role: selectedRole,
        ),
      ),
    );
  }

  Future<void> _handleEmailAuth() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();
    final name = _nameController.text.trim();

    if (email.isEmpty || password.isEmpty || (isSignUp && name.isEmpty)) {
      _showMsg('Tamam khane pur karein!');
      return;
    }

    setState(() => isLoading = true);
    try {
      if (isSignUp) {
        final cred = await FirebaseAuth.instance.createUserWithEmailAndPassword(
          email: email,
          password: password,
        );
        await cred.user?.updateDisplayName(name);
        await FirebaseFirestore.instance.collection('users').doc(cred.user!.uid).set({
          'name': name,
          'email': email,
          'role': selectedRole,
          'createdAt': FieldValue.serverTimestamp(),
        });
        await _goToHome(name, email);
      } else {
        final cred = await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: email,
          password: password,
        );
        final doc = await FirebaseFirestore.instance
            .collection('users')
            .doc(cred.user!.uid)
            .get();
        final savedName = doc.data()?['name'] ?? cred.user?.displayName ?? 'User';
        final savedRole = doc.data()?['role'] ?? selectedRole;
        selectedRole = savedRole;
        await _goToHome(savedName, email);
      }
    } on FirebaseAuthException catch (e) {
      _showMsg(e.message ?? 'Email/Password error!');
    } catch (e) {
      _showMsg('Error: $e');
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  Future<void> _handleForgotPassword() async {
    final email = _emailController.text.trim();
    if (email.isEmpty) {
      _showMsg('Pehle apna Email likhein phir Forgot Password dabayein!');
      return;
    }
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
      _showMsg('Password reset link aapke Gmail/Email par bhej diya gaya hai!');
    } catch (e) {
      _showMsg('Reset error: $e');
    }
  }

  Future<void> _sendPhoneOtp() async {
    String phone = _phoneController.text.trim();
    if (phone.isEmpty) {
      _showMsg('Mobile number likhein (jaise 03331234567)');
      return;
    }
    if (phone.startsWith('0')) {
      phone = '+92${phone.substring(1)}';
    } else if (!phone.startsWith('+')) {
      phone = '+92$phone';
    }

    setState(() => isLoading = true);
    await FirebaseAuth.instance.verifyPhoneNumber(
      phoneNumber: phone,
      verificationCompleted: (PhoneAuthCredential credential) async {
        final res = await FirebaseAuth.instance.signInWithCredential(credential);
        await _goToHome(
          _nameController.text.isNotEmpty ? _nameController.text.trim() : 'BugtiCab User',
          res.user?.phoneNumber ?? phone,
        );
      },
      verificationFailed: (FirebaseAuthException e) {
        setState(() => isLoading = false);
        _showMsg('OTP Failed: ${e.message}');
      },
      codeSent: (String verId, int? resendToken) {
        setState(() {
          _verificationId = verId;
          _otpSent = true;
          isLoading = false;
        });
        _showMsg('OTP code aapke number $phone par bhej diya gaya hai!');
      },
      codeAutoRetrievalTimeout: (String verId) {
        _verificationId = verId;
      },
    );
  }

  Future<void> _verifyOtpCode() async {
    final code = _otpController.text.trim();
    if (_verificationId == null || code.length < 6) {
      _showMsg('6-hindson ka OTP code likhein!');
      return;
    }
    setState(() => isLoading = true);
    try {
      final credential = PhoneAuthProvider.credential(
        verificationId: _verificationId!,
        smsCode: code,
      );
      final res = await FirebaseAuth.instance.signInWithCredential(credential);
      final userName = _nameController.text.trim().isNotEmpty
          ? _nameController.text.trim()
          : 'BugtiCab User';
      await FirebaseFirestore.instance.collection('users').doc(res.user!.uid).set({
        'name': userName,
        'phone': res.user?.phoneNumber ?? _phoneController.text.trim(),
        'role': selectedRole,
      }, SetOptions(merge: true));
      await _goToHome(userName, res.user?.phoneNumber ?? _phoneController.text.trim());
    } catch (e) {
      _showMsg('Ghalat OTP code!');
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  Future<void> _handleGoogleSignIn() async {
    setState(() => isLoading = true);
    try {
      final GoogleSignInAccount? googleUser = await GoogleSignIn().signIn();
      if (googleUser == null) {
        setState(() => isLoading = false);
        return;
      }
      final GoogleSignInAuthentication googleAuth = await googleUser.authentication;
      final OAuthCredential credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );
      final UserCredential userCred =
          await FirebaseAuth.instance.signInWithCredential(credential);

      await FirebaseFirestore.instance.collection('users').doc(userCred.user!.uid).set({
        'name': googleUser.displayName ?? 'Gmail User',
        'email': googleUser.email,
        'role': selectedRole,
      }, SetOptions(merge: true));

      await _goToHome(googleUser.displayName ?? 'Gmail User', googleUser.email);
    } catch (e) {
      _showMsg('Google Sign-In error: $e');
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 12),
              Center(
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFB300),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Icon(Icons.local_taxi, size: 48, color: Colors.black),
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'BugtiCab',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 30, fontWeight: FontWeight.bold),
              ),
              const Text(
                'Apni Sawari • Apna Kiraya (PKR)',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.black54, fontSize: 13),
              ),
              const SizedBox(height: 18),

              Row(
                children: [
                  Expanded(
                    child: ChoiceChip(
                      label: const Center(
                        child: Text('Sawari (Passenger)', style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                      selected: selectedRole == 'Sawari',
                      selectedColor: const Color(0xFFFFB300),
                      onSelected: (_) => setState(() => selectedRole = 'Sawari'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ChoiceChip(
                      label: const Center(
                        child: Text('Taxi Driver', style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                      selected: selectedRole == 'Driver',
                      selectedColor: const Color(0xFFFFB300),
                      onSelected: (_) => setState(() => selectedRole = 'Driver'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              Container(
                decoration: BoxDecoration(
                  color: Colors.grey.shade200,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: () => setState(() => authMethod = 'email'),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          decoration: BoxDecoration(
                            color: authMethod == 'email' ? Colors.black : Colors.transparent,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            'Email & Password',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: authMethod == 'email' ? Colors.white : Colors.black87,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: GestureDetector(
                        onTap: () => setState(() => authMethod = 'phone'),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          decoration: BoxDecoration(
                            color: authMethod == 'phone' ? Colors.black : Colors.transparent,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            'Phone OTP',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: authMethod == 'phone' ? Colors.white : Colors.black87,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              if (authMethod == 'email') ...[
                if (isSignUp) ...[
                  TextField(
                    controller: _nameController,
                    decoration: const InputDecoration(
                      labelText: 'Poora Naam',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.person),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                TextField(
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Email / Gmail Address',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.email_outlined),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _passwordController,
                  obscureText: obscurePassword,
                  decoration: InputDecoration(
                    labelText: 'Password',
                    border: const OutlineInputBorder(),
                    prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: IconButton(
                      icon: Icon(obscurePassword ? Icons.visibility_off : Icons.visibility),
                      onPressed: () => setState(() => obscurePassword = !obscurePassword),
                    ),
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Checkbox(
                          value: rememberMe,
                          activeColor: const Color(0xFFFFB300),
                          onChanged: (v) => setState(() => rememberMe = v ?? true),
                        ),
                        const Text('Remember me', style: TextStyle(fontSize: 13)),
                      ],
                    ),
                    TextButton(
                      onPressed: _handleForgotPassword,
                      child: const Text('Forgot Password?', style: TextStyle(fontSize: 13)),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFFFB300),
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: isLoading ? null : _handleEmailAuth,
                  child: isLoading
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black),
                        )
                      : Text(
                          isSignUp ? 'Sign Up (Naya Account)' : 'Sign In',
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                ),
                TextButton(
                  onPressed: () => setState(() => isSignUp = !isSignUp),
                  child: Text(
                    isSignUp
                        ? 'Pehle se account hai? Sign In karein'
                        : 'Naya account banana hai? Sign Up karein',
                  ),
                ),
              ],

              if (authMethod == 'phone') ...[
                TextField(
                  controller: _nameController,
                  decoration: const InputDecoration(
                    labelText: 'Aapka Naam (Optional)',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.person),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Mobile Number (03xx-xxxxxxx)',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.phone_android),
                  ),
                ),
                if (_otpSent) ...[
                  const SizedBox(height: 12),
                  TextField(
                    controller: _otpController,
                    keyboardType: TextInputType.number,
                    maxLength: 6,
                    decoration: const InputDecoration(
                      labelText: '6-Digit SMS OTP Code',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.sms),
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFFFB300),
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: isLoading ? null : (_otpSent ? _verifyOtpCode : _sendPhoneOtp),
                  child: isLoading
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black),
                        )
                      : Text(
                          _otpSent ? 'Verify OTP & Enter' : 'Send Phone OTP',
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                ),
              ],

              const SizedBox(height: 14),
              const Row(
                children: [
                  Expanded(child: Divider()),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 10),
                    child: Text('YA PHIR', style: TextStyle(color: Colors.grey, fontSize: 12)),
                  ),
                  Expanded(child: Divider()),
                ],
              ),
              const SizedBox(height: 14),

              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: Colors.black87,
                  side: BorderSide(color: Colors.grey.shade300, width: 1.5),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                icon: const GoogleLogoIcon(size: 22),
                label: const Text(
                  'Continue with Google / Gmail',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                ),
                onPressed: isLoading ? null : _handleGoogleSignIn,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// =========================================================
// 2. HOME MAP SCREEN (OFFLINE SATELLITE GPS + FARE BARGAIN)
// =========================================================
class HomeMapScreen extends StatefulWidget {
  final String userName;
  final String userContact;
  final String role;

  const HomeMapScreen({
    super.key,
    required this.userName,
    required this.userContact,
    required this.role,
  });

  @override
  State<HomeMapScreen> createState() => _HomeMapScreenState();
}

class _HomeMapScreenState extends State<HomeMapScreen> {
  final MapController _mapController = MapController();
  LatLng _currentPosition = const LatLng(28.6453, 69.1836); // Sui, Balochistan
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
    _startOfflineSatelliteGPS();
  }

  @override
  void dispose() {
    _positionStream?.cancel();
    super.dispose();
  }

  Future<void> _startOfflineSatelliteGPS() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) return;

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.deniedForever ||
        permission == LocationPermission.denied) {
      return;
    }

    final LocationSettings locationSettings = AndroidSettings(
      accuracy: LocationAccuracy.bestForNavigation,
      distanceFilter: 3,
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
      _mapController.move(_currentPosition, 16.0);

      if (widget.role == 'Driver' && _activeRideId != null) {
        FirebaseFirestore.instance.collection('rides').doc(_activeRideId).update({
          'driverLat': pos.latitude,
          'driverLng': pos.longitude,
        }).catchError((_) {});
      }
    });
  }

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
      setState(() {
        _routePoints = [start, end];
      });
    }
  }

  Future<void> _triggerRingAlert() async {
    for (int i = 0; i < 4; i++) {
      await HapticFeedback.vibrate();
      await SystemSound.play(SystemSoundType.alert);
      await Future.delayed(const Duration(milliseconds: 600));
    }
  }

  Future<void> _requestRide() async {
    if (_pickupController.text.isEmpty ||
        _dropController.text.isEmpty ||
        _fareController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pickup, Drop aur apna Kiraya (PKR) likhein!')),
      );
      return;
    }

    final docRef = await FirebaseFirestore.instance.collection('rides').add({
      'passengerName': widget.userName,
      'passengerContact': widget.userContact,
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

  Future<void> _acceptRide(String rideId, double pLat, double pLng, {String? customFare}) async {
    final updateData = <String, dynamic>{
      'status': 'accepted',
      'driverName': widget.userName,
      'driverContact': widget.userContact,
      'driverLat': _currentPosition.latitude,
      'driverLng': _currentPosition.longitude,
    };
    if (customFare != null && customFare.isNotEmpty) {
      updateData['fare'] = customFare;
    }

    await FirebaseFirestore.instance.collection('rides').doc(rideId).update(updateData);

    setState(() {
      _activeRideId = rideId;
    });

    await _fetchRoute(_currentPosition, LatLng(pLat, pLng));
  }

  void _showCounterOfferDialog(String rideId, String currentFare, double pLat, double pLng) {
    final counterController = TextEditingController(text: currentFare);
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Naya Kiraya Offer Karein (PKR)'),
        content: TextField(
          controller: counterController,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Driver Offer (PKR)',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFFB300)),
            onPressed: () {
              Navigator.pop(context);
              _acceptRide(rideId, pLat, pLng, customFare: counterController.text.trim());
            },
            child: const Text('Send Offer & Accept', style: TextStyle(color: Colors.black)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFFFFB300),
        title: Text(
          'BugtiCab • ${widget.role}',
          style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.black),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: Chip(
              backgroundColor: Colors.white,
              avatar: Icon(
                Icons.satellite_alt,
                size: 16,
                color: _gpsLocked ? Colors.green : Colors.orange,
              ),
              label: Text(
                _gpsLocked ? 'Offline GPS On' : 'Locating...',
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
      body: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: _currentPosition,
              initialZoom: 15.5,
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
                      color: Colors.blueAccent,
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
                      size: 38,
                    ),
                  ),
                ],
              ),
            ],
          ),

          Positioned(
            top: 14,
            right: 14,
            child: FloatingActionButton.small(
              backgroundColor: Colors.white,
              onPressed: () => _mapController.move(_currentPosition, 16.0),
              child: const Icon(Icons.gps_fixed, color: Colors.black),
            ),
          ),

          Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
                boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 12)],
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
          if (data == null) return const Text('Ride mukammal ya cancel ho gayi.');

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
                    ? 'Aapki Offer: PKR ${data['fare']} • Driver ka intezar...'
                    : 'Driver Aa Raha Hai! (${data['driverName']}) • Kiraya: PKR ${data['fare']}',
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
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
            hintText: 'Pickup Jagah (e.g. Sui Bazaar)',
            prefixIcon: Icon(Icons.trip_origin, color: Colors.green),
            isDense: true,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _dropController,
          decoration: const InputDecoration(
            hintText: 'Drop Jagah (e.g. Dera Bugti)',
            prefixIcon: Icon(Icons.location_on, color: Colors.red),
            isDense: true,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _fareController,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            hintText: 'Apni Marzi ka Kiraya (PKR)',
            prefixIcon: Icon(Icons.payments, color: Color(0xFFFFB300)),
            isDense: true,
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFFFB300),
              foregroundColor: Colors.black,
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            onPressed: _requestRide,
            child: const Text(
              'Sawari Request Bhejein',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDriverPanel() {
    return SizedBox(
      height: 220,
      child: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('rides')
            .where('status', isEqualTo: 'pending')
            .snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          final rides = snapshot.data!.docs;
          if (rides.isEmpty) {
            return const Center(child: Text('Abhi koi nayi sawari maujood nahi hai...'));
          }

          return ListView.builder(
            itemCount: rides.length,
            itemBuilder: (context, index) {
              final ride = rides[index];
              final data = ride.data() as Map<String, dynamic>;
              final pLat = (data['pickupLat'] as num).toDouble();
              final pLng = (data['pickupLng'] as num).toDouble();

              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${data['pickup']} ➔ ${data['drop']}',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      Text('${data['passengerName']} • Offer: PKR ${data['fare']}'),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
                              onPressed: () => _acceptRide(ride.id, pLat, pLng),
                              child: const Text('Accept', style: TextStyle(color: Colors.white)),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => _showCounterOfferDialog(
                                ride.id,
                                data['fare'].toString(),
                                pLat,
                                pLng,
                              ),
                              child: const Text('Counter Offer'),
                            ),
                          ),
                        ],
                      ),
                    ],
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
