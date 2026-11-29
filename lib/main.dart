import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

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
        primaryColor: const Color(0xFFFFB800),
        scaffoldBackgroundColor: const Color(0xFFF6F6F2),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFFFB800),
          primary: const Color(0xFFFFB800),
        ),
        useMaterial3: true,
      ),
      home: const AuthGate(),
    );
  }
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator(color: Color(0xFFFFB800))),
          );
        }
        if (snapshot.hasData && snapshot.data != null) {
          return const RoleRouterScreen();
        }
        return const AuthScreen();
      },
    );
  }
}

class RoleRouterScreen extends StatelessWidget {
  const RoleRouterScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser!;
    return FutureBuilder<DocumentSnapshot>(
      future: FirebaseFirestore.instance.collection('users').doc(user.uid).get(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator(color: Color(0xFFFFB800))),
          );
        }
        final data = snapshot.data?.data() as Map<String, dynamic>?;
        final role = data?['role'] ?? 'passenger';
        if (role == 'driver') {
          return const DriverHomeScreen();
        }
        return const PassengerHomeScreen();
      },
    );
  }
}

// ==========================================
// REAL 4-COLOR GOOGLE "G" LOGO WIDGET
// ==========================================
class GoogleRealLogo extends StatelessWidget {
  final double size;
  const GoogleRealLogo({super.key, this.size = 24});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _GoogleLogoPainter(),
      ),
    );
  }
}

class _GoogleLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    final Offset center = Offset(w / 2, h / 2);
    final double radius = w * 0.42;
    final double strokeWidth = w * 0.18;

    final Paint paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.butt;

    final Rect rect = Rect.fromCircle(center: center, radius: radius);

    // Red (Top)
    paint.color = const Color(0xFFEA4335);
    canvas.drawArc(rect, -math.pi * 0.80, math.pi * 0.62, false, paint);

    // Yellow (Left)
    paint.color = const Color(0xFFFBBC05);
    canvas.drawArc(rect, math.pi * 0.78, math.pi * 0.42, false, paint);

    // Green (Bottom)
    paint.color = const Color(0xFF34A853);
    canvas.drawArc(rect, math.pi * 0.22, math.pi * 0.56, false, paint);

    // Blue (Right arc)
    paint.color = const Color(0xFF4285F4);
    canvas.drawArc(rect, -math.pi * 0.05, math.pi * 0.28, false, paint);

    // Blue Horizontal Bar
    final Paint barPaint = Paint()
      ..color = const Color(0xFF4285F4)
      ..style = PaintingStyle.fill;
    canvas.drawRect(
      Rect.fromLTWH(w * 0.50, h * 0.41, w * 0.42, strokeWidth),
      barPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// ==========================================
// 1. AUTH SCREEN (100% ENGLISH + GMAIL SIGN-UP & LOGIN)
// ==========================================
class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  String _selectedRole = 'passenger';
  bool _isPhoneMode = false;
  bool _isSignUp = false;
  bool _obscurePassword = true;
  bool _rememberMe = true;
  bool _isLoading = false;

  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _phoneController = TextEditingController();
  final _otpController = TextEditingController();
  final _vehicleController = TextEditingController();

  String? _verificationId;
  bool _otpSent = false;

  void _showMessage(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? Colors.red.shade700 : Colors.black87,
      ),
    );
  }

  Future<void> _saveUserProfile(User user, {String? name, String? phone, String? vehicle}) async {
    final docRef = FirebaseFirestore.instance.collection('users').doc(user.uid);
    final doc = await docRef.get();
    if (!doc.exists || _isSignUp) {
      await docRef.set({
        'uid': user.uid,
        'name': (name != null && name.isNotEmpty) ? name : (user.displayName ?? 'BugtiCab User'),
        'email': user.email ?? '',
        'phone': (phone != null && phone.isNotEmpty) ? phone : (user.phoneNumber ?? ''),
        'role': _selectedRole,
        'vehicle': vehicle ?? '',
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } else {
      await docRef.set({
        'role': _selectedRole,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    }
  }

  Future<void> _handleEmailAuth() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    if (email.isEmpty || password.isEmpty) {
      _showMessage('Please enter both email and password.', isError: true);
      return;
    }

    setState(() => _isLoading = true);
    try {
      UserCredential cred;
      if (_isSignUp) {
        cred = await FirebaseAuth.instance.createUserWithEmailAndPassword(
          email: email,
          password: password,
        );
        await _saveUserProfile(
          cred.user!,
          name: _nameController.text.trim(),
          phone: _phoneController.text.trim(),
          vehicle: _vehicleController.text.trim(),
        );
      } else {
        cred = await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: email,
          password: password,
        );
        await _saveUserProfile(cred.user!);
      }
    } on FirebaseAuthException catch (e) {
      _showMessage(e.message ?? 'Authentication failed.', isError: true);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _handleForgotPassword() async {
    final email = _emailController.text.trim();
    if (email.isEmpty) {
      _showMessage('Enter your email address first to reset password.', isError: true);
      return;
    }
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
      _showMessage('Password reset link sent to $email');
    } catch (e) {
      _showMessage('Could not send reset email. Check your address.', isError: true);
    }
  }

  Future<void> _sendPhoneOtp() async {
    String phone = _phoneController.text.trim();
    if (phone.isEmpty) {
      _showMessage('Please enter your phone number (e.g. +923001234567).', isError: true);
      return;
    }
    if (!phone.startsWith('+')) {
      phone = '+92${phone.replaceFirst(RegExp(r'^0+'), '')}';
    }

    setState(() => _isLoading = true);
    await FirebaseAuth.instance.verifyPhoneNumber(
      phoneNumber: phone,
      verificationCompleted: (PhoneAuthCredential credential) async {
        final cred = await FirebaseAuth.instance.signInWithCredential(credential);
        await _saveUserProfile(cred.user!, phone: phone);
      },
      verificationFailed: (FirebaseAuthException e) {
        setState(() => _isLoading = false);
        _showMessage(e.message ?? 'OTP verification failed.', isError: true);
      },
      codeSent: (String verId, int? resendToken) {
        setState(() {
          _verificationId = verId;
          _otpSent = true;
          _isLoading = false;
        });
        _showMessage('Verification code sent to $phone');
      },
      codeAutoRetrievalTimeout: (String verId) {
        _verificationId = verId;
      },
    );
  }

  Future<void> _verifyOtp() async {
    if (_verificationId == null || _otpController.text.trim().isEmpty) return;
    setState(() => _isLoading = true);
    try {
      final credential = PhoneAuthProvider.credential(
        verificationId: _verificationId!,
        smsCode: _otpController.text.trim(),
      );
      final cred = await FirebaseAuth.instance.signInWithCredential(credential);
      await _saveUserProfile(cred.user!, phone: _phoneController.text.trim());
    } catch (e) {
      _showMessage('Invalid OTP code. Please try again.', isError: true);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // Gmail Sign-Up & Sign-In (Works for both new & existing accounts)
  Future<void> _handleGoogleSignIn() async {
    setState(() => _isLoading = true);
    try {
      final GoogleSignIn googleSignIn = GoogleSignIn(scopes: ['email', 'profile']);
      // Sign out first so user can always choose their Gmail account cleanly
      await googleSignIn.signOut();
      final GoogleSignInAccount? googleUser = await googleSignIn.signIn();
      if (googleUser == null) {
        setState(() => _isLoading = false);
        return;
      }
      final GoogleSignInAuthentication googleAuth = await googleUser.authentication;
      final AuthCredential credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );
      final UserCredential cred = await FirebaseAuth.instance.signInWithCredential(credential);
      if (cred.user != null) {
        await _saveUserProfile(
          cred.user!,
          name: googleUser.displayName ?? cred.user!.displayName,
        );
      }
    } on FirebaseAuthException catch (e) {
      _showMessage('Gmail Auth Error: ${e.message ?? e.code}', isError: true);
    } catch (e) {
      _showMessage('Gmail Sign-In failed. Check Firebase Google Auth setup.', isError: true);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
          child: Column(
            children: [
              const SizedBox(height: 12),
              Container(
                width: 84,
                height: 84,
                decoration: BoxDecoration(
                  color: const Color(0xFFFFB800),
                  borderRadius: BorderRadius.circular(22),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFFFB800).withOpacity(0.35),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: const Icon(Icons.local_taxi_rounded, size: 46, color: Colors.black87),
              ),
              const SizedBox(height: 16),
              const Text(
                'BugtiCab',
                style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: Color(0xFF1E1E1E)),
              ),
              const SizedBox(height: 4),
              Text(
                'Your Ride • Your Fare (PKR)',
                style: TextStyle(fontSize: 14, color: Colors.grey.shade700, fontWeight: FontWeight.w500),
              ),
              const SizedBox(height: 24),

              Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() => _selectedRole = 'passenger'),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        decoration: BoxDecoration(
                          color: _selectedRole == 'passenger' ? const Color(0xFFFFB800) : Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: _selectedRole == 'passenger' ? const Color(0xFFFFB800) : Colors.grey.shade300,
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (_selectedRole == 'passenger')
                              const Padding(
                                padding: EdgeInsets.only(right: 6),
                                child: Icon(Icons.check, size: 18, color: Colors.black87),
                              ),
                            const Text(
                              'Passenger',
                              style: TextStyle(fontWeight: FontWeight.w700, color: Colors.black87),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() => _selectedRole = 'driver'),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        decoration: BoxDecoration(
                          color: _selectedRole == 'driver' ? const Color(0xFFFFB800) : Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: _selectedRole == 'driver' ? const Color(0xFFFFB800) : Colors.grey.shade300,
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (_selectedRole == 'driver')
                              const Padding(
                                padding: EdgeInsets.only(right: 6),
                                child: Icon(Icons.check, size: 18, color: Colors.black87),
                              ),
                            const Text(
                              'Taxi Driver',
                              style: TextStyle(fontWeight: FontWeight.w700, color: Colors.black87),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),

              Container(
                decoration: BoxDecoration(
                  color: Colors.grey.shade200,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: () => setState(() => _isPhoneMode = false),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          decoration: BoxDecoration(
                            color: !_isPhoneMode ? const Color(0xFF141414) : Colors.transparent,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Center(
                            child: Text(
                              'Email & Password',
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: !_isPhoneMode ? Colors.white : Colors.black87,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: GestureDetector(
                        onTap: () => setState(() => _isPhoneMode = true),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          decoration: BoxDecoration(
                            color: _isPhoneMode ? const Color(0xFF141414) : Colors.transparent,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Center(
                            child: Text(
                              'Phone OTP',
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: _isPhoneMode ? Colors.white : Colors.black87,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              if (!_isPhoneMode) ...[
                if (_isSignUp) ...[
                  TextField(
                    controller: _nameController,
                    decoration: InputDecoration(
                      labelText: 'Full Name',
                      prefixIcon: const Icon(Icons.person_outline),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      filled: true,
                      fillColor: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    decoration: InputDecoration(
                      labelText: 'Phone Number (for recovery)',
                      prefixIcon: const Icon(Icons.phone_outlined),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      filled: true,
                      fillColor: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (_selectedRole == 'driver') ...[
                    TextField(
                      controller: _vehicleController,
                      decoration: InputDecoration(
                        labelText: 'Car Model & Plate Number',
                        prefixIcon: const Icon(Icons.directions_car_outlined),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        filled: true,
                        fillColor: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                ],
                TextField(
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  decoration: InputDecoration(
                    labelText: 'Email Address',
                    prefixIcon: const Icon(Icons.mail_outline),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    filled: true,
                    fillColor: Colors.white,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _passwordController,
                  obscureText: _obscurePassword,
                  decoration: InputDecoration(
                    labelText: 'Password',
                    prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: IconButton(
                      icon: Icon(_obscurePassword ? Icons.visibility_off : Icons.visibility),
                      onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                    ),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    filled: true,
                    fillColor: Colors.white,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Checkbox(
                          value: _rememberMe,
                          activeColor: const Color(0xFFFFB800),
                          onChanged: (v) => setState(() => _rememberMe = v ?? true),
                        ),
                        const Text('Remember me'),
                      ],
                    ),
                    TextButton(
                      onPressed: _handleForgotPassword,
                      child: const Text(
                        'Forgot Password?',
                        style: TextStyle(color: Color(0xFF9A6B00), fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFFFB800),
                      foregroundColor: Colors.black87,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      elevation: 0,
                    ),
                    onPressed: _isLoading ? null : _handleEmailAuth,
                    child: _isLoading
                        ? const CircularProgressIndicator(color: Colors.black87)
                        : Text(
                            _isSignUp ? 'Create Account' : 'Sign In',
                            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                          ),
                  ),
                ),
                const SizedBox(height: 14),
                GestureDetector(
                  onTap: () => setState(() => _isSignUp = !_isSignUp),
                  child: Text(
                    _isSignUp
                        ? 'Already have an account? Sign In'
                        : 'New to BugtiCab? Create an Account',
                    style: const TextStyle(
                      color: Color(0xFF9A6B00),
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                ),
              ] else ...[
                TextField(
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  decoration: InputDecoration(
                    labelText: 'Mobile Number (+923...)',
                    prefixIcon: const Icon(Icons.phone_android),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    filled: true,
                    fillColor: Colors.white,
                  ),
                ),
                if (_otpSent) ...[
                  const SizedBox(height: 12),
                  TextField(
                    controller: _otpController,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: '6-Digit SMS Code',
                      prefixIcon: const Icon(Icons.sms_outlined),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      filled: true,
                      fillColor: Colors.white,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFFFB800),
                      foregroundColor: Colors.black87,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    onPressed: _isLoading ? null : (_otpSent ? _verifyOtp : _sendPhoneOtp),
                    child: _isLoading
                        ? const CircularProgressIndicator(color: Colors.black87)
                        : Text(
                            _otpSent ? 'Verify & Continue' : 'Send OTP Code',
                            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                          ),
                  ),
                ),
              ],

              const SizedBox(height: 22),
              Row(
                children: [
                  Expanded(child: Divider(color: Colors.grey.shade400)),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Text('OR', style: TextStyle(color: Colors.grey.shade600, fontWeight: FontWeight.w600)),
                  ),
                  Expanded(child: Divider(color: Colors.grey.shade400)),
                ],
              ),
              const SizedBox(height: 18),

              // REAL 4-COLOR GOOGLE / GMAIL BUTTON
              SizedBox(
                width: double.infinity,
                height: 52,
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    backgroundColor: Colors.white,
                    side: BorderSide(color: Colors.grey.shade300, width: 1.3),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: _isLoading ? null : _handleGoogleSignIn,
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      GoogleRealLogo(size: 24),
                      SizedBox(width: 12),
                      Text(
                        'Continue with Google / Gmail',
                        style: TextStyle(
                          color: Color(0xFF1F1F1F),
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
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
// 2. PASSENGER HOME SCREEN
// ==========================================
class PassengerHomeScreen extends StatefulWidget {
  const PassengerHomeScreen({super.key});

  @override
  State<PassengerHomeScreen> createState() => _PassengerHomeScreenState();
}

class _PassengerHomeScreenState extends State<PassengerHomeScreen> {
  final MapController _mapController = MapController();
  LatLng _currentLocation = const LatLng(28.6333, 69.1833);
  final _pickupController = TextEditingController();
  final _dropController = TextEditingController();
  final _fareController = TextEditingController();

  String? _activeRideId;
  bool _hasAlertedAcceptance = false;
  Timer? _ringTimer;
  int _mapStyleIndex = 0;

  var _mapStyles = [
    {
      'name': 'Modern Street',
      'url': 'https://server.arcgisonline.com/ArcGIS/rest/services/World_Street_Map/MapServer/tile/{z}/{y}/{x}',
    },
    {
      'name': 'Satellite HD',
      'url': 'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}',
    },
    {
      'name': 'Topographic',
      'url': 'https://server.arcgisonline.com/ArcGIS/rest/services/World_Topo_Map/MapServer/tile/{z}/{y}/{x}',
    },
  ];

  @override
  void initState() {
    super.initState();
    _initGPS();
  }

  @override
  void dispose() {
    _ringTimer?.cancel();
    super.dispose();
  }

  Future<void> _initGPS() async {
    try {
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.whileInUse || permission == LocationPermission.always) {
        final pos = await Geolocator.getCurrentPosition(
          locationSettings: AndroidSettings(
            accuracy: LocationAccuracy.high,
            forceLocationManager: true,
          ),
        );
        if (mounted) {
          setState(() {
            _currentLocation = LatLng(pos.latitude, pos.longitude);
          });
          _mapController.move(_currentLocation, 15.5);
        }
      }
    } catch (_) {}
  }

  void _triggerDriverAcceptedAlert() {
    if (_hasAlertedAcceptance) return;
    _hasAlertedAcceptance = true;

    int count = 0;
    _ringTimer?.cancel();
    _ringTimer = Timer.periodic(const Duration(milliseconds: 900), (timer) {
      SystemSound.play(SystemSoundType.alert);
      HapticFeedback.heavyImpact();
      count++;
      if (count >= 6) {
        timer.cancel();
      }
    });

    if (mounted) {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: const Row(
            children: [
              Icon(Icons.notifications_active, color: Color(0xFFFFB800), size: 30),
              SizedBox(width: 10),
              Text('Driver Accepted!', style: TextStyle(fontWeight: FontWeight.w800)),
            ],
          ),
          content: const Text(
            'A BugtiCab driver has accepted your ride offer and is heading to your pickup point.',
            style: TextStyle(fontSize: 15),
          ),
          actions: [
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFFFB800),
                foregroundColor: Colors.black87,
              ),
              onPressed: () {
                _ringTimer?.cancel();
                Navigator.pop(ctx);
              },
              child: const Text('Got It', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      );
    }
  }

  Future<void> _requestRide() async {
    final pickup = _pickupController.text.trim();
    final drop = _dropController.text.trim();
    final fare = _fareController.text.trim();

    if (pickup.isEmpty || drop.isEmpty || fare.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter pickup, destination, and your fare offer.')),
      );
      return;
    }

    final user = FirebaseAuth.instance.currentUser!;
    _hasAlertedAcceptance = false;

    final docRef = await FirebaseFirestore.instance.collection('rides').add({
      'passengerId': user.uid,
      'passengerEmail': user.email ?? '',
      'pickupAddress': pickup,
      'dropAddress': drop,
      'farePKR': int.tryParse(fare) ?? 200,
      'pickupLat': _currentLocation.latitude,
      'pickupLng': _currentLocation.longitude,
      'status': 'searching',
      'driverId': null,
      'driverName': null,
      'createdAt': FieldValue.serverTimestamp(),
    });

    setState(() {
      _activeRideId = docRef.id;
    });
  }

  Future<void> _cancelRide() async {
    if (_activeRideId == null) return;
    _ringTimer?.cancel();
    await FirebaseFirestore.instance.collection('rides').doc(_activeRideId).update({
      'status': 'cancelled',
    });
    setState(() {
      _activeRideId = null;
      _hasAlertedAcceptance = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFFFFB800),
        elevation: 0,
        title: const Text(
          'BugtiCab • Passenger',
          style: TextStyle(color: Colors.black87, fontWeight: FontWeight.w800, fontSize: 19),
        ),
        actions: [
          Container(
            margin: const EdgeInsets.symmetric(vertical: 10),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Row(
              children: [
                Icon(Icons.satellite_alt, size: 15, color: Colors.green),
                SizedBox(width: 4),
                Text('GPS Ready', style: TextStyle(color: Colors.black87, fontSize: 12, fontWeight: FontWeight.w700)),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.logout, color: Colors.black87),
            tooltip: 'Sign Out',
            onPressed: () => FirebaseAuth.instance.signOut(),
          ),
        ],
      ),
      body: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: _currentLocation,
              initialZoom: 15.0,
              onTap: (tapPos, point) {
                setState(() => _currentLocation = point);
              },
            ),
            children: [
              TileLayer(
                urlTemplate: _mapStyles[_mapStyleIndex]['url']!,
                userAgentPackageName: 'com.farhanbugti.bugticab',
              ),
              MarkerLayer(
                markers: [
                  Marker(
                    point: _currentLocation,
                    width: 54,
                    height: 54,
                    child: Container(
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFB800).withOpacity(0.25),
                        shape: BoxShape.circle,
                      ),
                      child: const Center(
                        child: Icon(Icons.my_location, color: Color(0xFF141414), size: 30),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),

          Positioned(
            top: 14,
            right: 14,
            child: Column(
              children: [
                FloatingActionButton.small(
                  heroTag: 'gps_btn',
                  backgroundColor: Colors.white,
                  onPressed: _initGPS,
                  child: const Icon(Icons.gps_fixed, color: Colors.black87),
                ),
                const SizedBox(height: 8),
                FloatingActionButton.small(
                  heroTag: 'layer_btn',
                  backgroundColor: Colors.white,
                  onPressed: () {
                    setState(() {
                      _mapStyleIndex = (_mapStyleIndex + 1) % _mapStyles.length;
                    });
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Map Style: ${_mapStyles[_mapStyleIndex]['name']}'),
                        duration: const Duration(seconds: 1),
                      ),
                    );
                  },
                  child: const Icon(Icons.layers_rounded, color: Colors.black87),
                ),
              ],
            ),
          ),

          Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 14, offset: Offset(0, -4))],
              ),
              child: _activeRideId == null ? _buildBookingForm() : _buildActiveRideTracker(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBookingForm() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          controller: _pickupController,
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.radio_button_checked, color: Colors.green),
            hintText: 'Pickup Location (e.g. Sui Bazaar)',
            border: UnderlineInputBorder(),
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _dropController,
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.location_on, color: Colors.red),
            hintText: 'Drop-off Destination (e.g. Dera Bugti)',
            border: UnderlineInputBorder(),
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _fareController,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.payments_outlined, color: Color(0xFFFFB800)),
            hintText: 'Offer Your Fare (PKR)',
            border: InputBorder.none,
          ),
        ),
        const SizedBox(height: 14),
        SizedBox(
          width: double.infinity,
          height: 52,
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFFFB800),
              foregroundColor: Colors.black87,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              elevation: 0,
            ),
            onPressed: _requestRide,
            child: const Text(
              'Request a Ride',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildActiveRideTracker() {
    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance.collection('rides').doc(_activeRideId).snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator(color: Color(0xFFFFB800)));
        }
        final data = snapshot.data!.data() as Map<String, dynamic>?;
        final status = data?['status'] ?? 'searching';

        if (status == 'accepted') {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _triggerDriverAcceptedAlert();
          });
        }

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(
                  status == 'accepted' ? Icons.check_circle : Icons.search_rounded,
                  color: status == 'accepted' ? Colors.green : const Color(0xFFFFB800),
                  size: 32,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        status == 'accepted'
                            ? 'Driver is on the way!'
                            : 'Searching for nearby drivers...',
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                      ),
                      Text(
                        '${data?['pickupAddress']} → ${data?['dropAddress']} • PKR ${data?['farePKR']}',
                        style: TextStyle(color: Colors.grey.shade700, fontSize: 13),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.red,
                  side: const BorderSide(color: Colors.red),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: _cancelRide,
                child: const Text('Cancel Ride', style: TextStyle(fontWeight: FontWeight.w700)),
              ),
            ),
          ],
        );
      },
    );
  }
}

// ==========================================
// 3. DRIVER HOME SCREEN
// ==========================================
class DriverHomeScreen extends StatefulWidget {
  const DriverHomeScreen({super.key});

  @override
  State<DriverHomeScreen> createState() => _DriverHomeScreenState();
}

class _DriverHomeScreenState extends State<DriverHomeScreen> {
  final MapController _mapController = MapController();
  LatLng _driverLocation = const LatLng(28.6350, 69.1850);
  LatLng? _passengerPickupLocation;
  var _routePoints = <LatLng>[];
  String? _acceptedRideId;
  int _mapStyleIndex = 0;

  var _mapStyles = [
    {
      'name': 'Modern Street',
      'url': 'https://server.arcgisonline.com/ArcGIS/rest/services/World_Street_Map/MapServer/tile/{z}/{y}/{x}',
    },
    {
      'name': 'Satellite HD',
      'url': 'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}',
    },
    {
      'name': 'Topographic',
      'url': 'https://server.arcgisonline.com/ArcGIS/rest/services/World_Topo_Map/MapServer/tile/{z}/{y}/{x}',
    },
  ];

  @override
  void initState() {
    super.initState();
    _initDriverGPS();
  }

  Future<void> _initDriverGPS() async {
    try {
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.whileInUse || permission == LocationPermission.always) {
        final pos = await Geolocator.getCurrentPosition(
          locationSettings: AndroidSettings(
            accuracy: LocationAccuracy.high,
            forceLocationManager: true,
          ),
        );
        if (mounted) {
          setState(() {
            _driverLocation = LatLng(pos.latitude, pos.longitude);
          });
          _mapController.move(_driverLocation, 15.0);
        }
      }
    } catch (_) {}
  }

  Future<void> _fetchPickupRoute(LatLng destination) async {
    setState(() {
      _passengerPickupLocation = destination;
      _routePoints = [_driverLocation, destination];
    });

    try {
      final url = Uri.parse(
        'https://router.project-osrm.org/route/v1/driving/'
        '${_driverLocation.longitude},${_driverLocation.latitude};'
        '${destination.longitude},${destination.latitude}?overview=full&geometries=geojson',
      );
      final response = await http.get(url).timeout(const Duration(seconds: 6));
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final coords = data['routes'][0]['geometry']['coordinates'] as List;
        if (mounted) {
          setState(() {
            _routePoints = coords.map((c) => LatLng(c[1].toDouble(), c[0].toDouble())).toList();
          });
        }
      }
    } catch (_) {}
  }

  Future<void> _acceptRide(String rideId, Map<String, dynamic> rideData) async {
    final user = FirebaseAuth.instance.currentUser!;
    await FirebaseFirestore.instance.collection('rides').doc(rideId).update({
      'status': 'accepted',
      'driverId': user.uid,
      'driverEmail': user.email ?? '',
    });

    final lat = (rideData['pickupLat'] ?? 28.6333).toDouble();
    final lng = (rideData['pickupLng'] ?? 69.1833).toDouble();
    final pickupPoint = LatLng(lat, lng);

    setState(() {
      _acceptedRideId = rideId;
    });
    await _fetchPickupRoute(pickupPoint);
    _mapController.move(pickupPoint, 14.5);
  }

  Future<void> _completeRide() async {
    if (_acceptedRideId == null) return;
    await FirebaseFirestore.instance.collection('rides').doc(_acceptedRideId).update({
      'status': 'completed',
    });
    setState(() {
      _acceptedRideId = null;
      _passengerPickupLocation = null;
      _routePoints = [];
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF141414),
        title: const Text(
          'BugtiCab • Driver Mode',
          style: TextStyle(color: Color(0xFFFFB800), fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.layers_rounded, color: Colors.white),
            onPressed: () {
              setState(() {
                _mapStyleIndex = (_mapStyleIndex + 1) % _mapStyles.length;
              });
            },
          ),
          IconButton(
            icon: const Icon(Icons.logout, color: Colors.white),
            onPressed: () => FirebaseAuth.instance.signOut(),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            flex: 5,
            child: FlutterMap(
              mapController: _mapController,
              options: MapOptions(
                initialCenter: _driverLocation,
                initialZoom: 14.5,
              ),
              children: [
                TileLayer(
                  urlTemplate: _mapStyles[_mapStyleIndex]['url']!,
                  userAgentPackageName: 'com.farhanbugti.bugticab',
                ),
                if (_routePoints.isNotEmpty)
                  PolylineLayer(
                    polylines: [
                      Polyline(
                        points: _routePoints,
                        strokeWidth: 5.5,
                        color: const Color(0xFFFFB800),
                        borderStrokeWidth: 2.0,
                        borderColor: Colors.black87,
                      ),
                    ],
                  ),
                MarkerLayer(
                  markers: [
                    Marker(
                      point: _driverLocation,
                      width: 48,
                      height: 48,
                      child: const Icon(Icons.local_taxi, color: Colors.black87, size: 34),
                    ),
                    if (_passengerPickupLocation != null)
                      Marker(
                        point: _passengerPickupLocation!,
                        width: 48,
                        height: 48,
                        child: const Icon(Icons.person_pin_circle, color: Colors.green, size: 40),
                      ),
                  ],
                ),
              ],
            ),
          ),

          Expanded(
            flex: 4,
            child: Container(
              padding: const EdgeInsets.all(16),
              color: Colors.white,
              child: _acceptedRideId != null
                  ? Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.navigation_rounded, color: Color(0xFFFFB800), size: 42),
                        const SizedBox(height: 8),
                        const Text(
                          'Navigating to Passenger Pickup',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Follow the yellow route line on the map to reach your passenger.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.black54),
                        ),
                        const SizedBox(height: 18),
                        SizedBox(
                          width: double.infinity,
                          height: 50,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.green,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            ),
                            onPressed: _completeRide,
                            child: const Text('Complete Ride', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                          ),
                        ),
                      ],
                    )
                  : StreamBuilder<QuerySnapshot>(
                      stream: FirebaseFirestore.instance
                          .collection('rides')
                          .where('status', isEqualTo: 'searching')
                          .snapshots(),
                      builder: (context, snapshot) {
                        if (!snapshot.hasData) {
                          return const Center(child: CircularProgressIndicator(color: Color(0xFFFFB800)));
                        }
                        final docs = snapshot.data!.docs;
                        if (docs.isEmpty) {
                          return const Center(
                            child: Text(
                              'No active ride requests right now.\nWaiting for passengers...',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: Colors.grey, fontSize: 15),
                            ),
                          );
                        }
                        return ListView.builder(
                          itemCount: docs.length,
                          itemBuilder: (context, index) {
                            final doc = docs[index];
                            final ride = doc.data() as Map<String, dynamic>;
                            return Card(
                              margin: const EdgeInsets.only(bottom: 10),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                              child: ListTile(
                                title: Text(
                                  '${ride['pickupAddress']} → ${ride['dropAddress']}',
                                  style: const TextStyle(fontWeight: FontWeight.w700),
                                ),
                                subtitle: Text(
                                  'Offer: PKR ${ride['farePKR']}',
                                  style: const TextStyle(color: Colors.green, fontWeight: FontWeight.w800),
                                ),
                                trailing: ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFFFFB800),
                                    foregroundColor: Colors.black87,
                                  ),
                                  onPressed: () => _acceptRide(doc.id, ride),
                                  child: const Text('Accept', style: TextStyle(fontWeight: FontWeight.bold)),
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
