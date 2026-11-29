import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:geolocator/geolocator.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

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
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF121212),
        primaryColor: const Color(0xFFFFC107),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFFFFC107),
          secondary: Color(0xFFFFC107),
          surface: Color(0xFF1E1E1E),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF1E1E1E),
          foregroundColor: Color(0xFFFFC107),
          elevation: 0,
        ),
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
            body: Center(
              child: CircularProgressIndicator(color: Color(0xFFFFC107)),
            ),
          );
        }
        if (snapshot.hasData && snapshot.data != null) {
          return RoleRouter(user: snapshot.data!);
        }
        return const AuthScreen();
      },
    );
  }
}

class RoleRouter extends StatelessWidget {
  final User user;
  const RoleRouter({super.key, required this.user});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(
              child: CircularProgressIndicator(color: Color(0xFFFFC107)),
            ),
          );
        }
        if (!snapshot.hasData || !snapshot.data!.exists) {
          return CompleteProfileScreen(user: user);
        }
        final profile = snapshot.data!.data() as Map<String, dynamic>;
        final role = profile['role'] ?? 'passenger';
        if (role == 'driver') {
          return DriverHomeScreen(user: user, profile: profile);
        }
        return PassengerHomeScreen(user: user, profile: profile);
      },
    );
  }
}

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  bool _isLogin = false;
  bool _isDriver = false;
  bool _loading = false;
  bool _hidePassword = true;

  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _cityCtrl = TextEditingController(text: 'Dera Bugti');
  final _addressCtrl = TextEditingController();
  final _carModelCtrl = TextEditingController();
  final _carColorCtrl = TextEditingController();
  final _carPlateCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();

  void _showMsg(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _submitEmailAuth() async {
    final email = _emailCtrl.text.trim();
    final password = _passwordCtrl.text.trim();

    if (_isLogin) {
      if (email.isEmpty || password.isEmpty) {
        _showMsg('Please enter your email and password.');
        return;
      }
      setState(() => _loading = true);
      try {
        await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: email,
          password: password,
        );
      } catch (e) {
        _showMsg('Login failed: $e');
      } finally {
        if (mounted) setState(() => _loading = false);
      }
      return;
    }

    if (_nameCtrl.text.trim().isEmpty ||
        _phoneCtrl.text.trim().isEmpty ||
        _cityCtrl.text.trim().isEmpty ||
        _addressCtrl.text.trim().isEmpty ||
        email.isEmpty ||
        password.length < 6) {
      _showMsg('Please fill all required fields (password min 6 characters).');
      return;
    }

    if (_isDriver &&
        (_carModelCtrl.text.trim().isEmpty ||
            _carColorCtrl.text.trim().isEmpty ||
            _carPlateCtrl.text.trim().isEmpty)) {
      _showMsg('Car model, color, and number plate are required for drivers.');
      return;
    }

    setState(() => _loading = true);
    try {
      final cred = await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      await cred.user?.updateDisplayName(_nameCtrl.text.trim());
      await FirebaseFirestore.instance
          .collection('users')
          .doc(cred.user!.uid)
          .set({
        'uid': cred.user!.uid,
        'role': _isDriver ? 'driver' : 'passenger',
        'name': _nameCtrl.text.trim(),
        'phone': _phoneCtrl.text.trim(),
        'city': _cityCtrl.text.trim(),
        'address': _addressCtrl.text.trim(),
        'carModel': _isDriver ? _carModelCtrl.text.trim() : '',
        'carColor': _isDriver ? _carColorCtrl.text.trim() : '',
        'carPlate': _isDriver ? _carPlateCtrl.text.trim().toUpperCase() : '',
        'email': email,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      _showMsg('Sign up failed: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _signInWithGoogle() async {
    setState(() => _loading = true);
    try {
      await FirebaseAuth.instance.signInWithProvider(GoogleAuthProvider());
    } catch (e) {
      _showMsg('Google Sign-In failed: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _openPhoneOtpDialog() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const PhoneOtpScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const SizedBox(height: 10),
            Center(
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFF1E1E1E),
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFFFFC107), width: 2),
                ),
                child: const Icon(
                  Icons.local_taxi_rounded,
                  size: 48,
                  color: Color(0xFFFFC107),
                ),
              ),
            ),
            const SizedBox(height: 12),
            const Center(
              child: Text(
                'BugtiCab',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFFFFC107),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    onPressed: () => setState(() => _isLogin = false),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: !_isLogin
                          ? const Color(0xFFFFC107)
                          : const Color(0xFF1E1E1E),
                      foregroundColor: !_isLogin ? Colors.black : Colors.white,
                    ),
                    child: const Text(
                      'Sign Up',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () => setState(() => _isLogin = true),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _isLogin
                          ? const Color(0xFFFFC107)
                          : const Color(0xFF1E1E1E),
                      foregroundColor: _isLogin ? Colors.black : Colors.white,
                    ),
                    child: const Text(
                      'Log In',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            if (!_isLogin) ...[
              const Text(
                'Choose Account Type',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Color(0xFFFFC107),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _RoleCard(
                      label: 'Passenger',
                      icon: Icons.person_rounded,
                      selected: !_isDriver,
                      onTap: () => setState(() => _isDriver = false),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _RoleCard(
                      label: 'Driver',
                      icon: Icons.local_taxi_rounded,
                      selected: _isDriver,
                      onTap: () => setState(() => _isDriver = true),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _inputField(_nameCtrl, 'Full Name', Icons.person_outline),
              _inputField(
                _phoneCtrl,
                'Phone / WhatsApp Number',
                Icons.phone,
                keyboard: TextInputType.phone,
              ),
              _inputField(_cityCtrl, 'City', Icons.location_city),
              _inputField(_addressCtrl, 'Address', Icons.home_outlined),
              if (_isDriver) ...[
                _inputField(
                  _carModelCtrl,
                  'Car Model (e.g. Toyota Corolla)',
                  Icons.directions_car,
                ),
                _inputField(
                  _carColorCtrl,
                  'Car Color (e.g. White)',
                  Icons.color_lens_outlined,
                ),
                _inputField(
                  _carPlateCtrl,
                  'Car Number Plate (e.g. DB-123)',
                  Icons.confirmation_number_outlined,
                ),
              ],
            ],
            _inputField(
              _emailCtrl,
              'Email Address',
              Icons.email_outlined,
              keyboard: TextInputType.emailAddress,
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: TextField(
                controller: _passwordCtrl,
                obscureText: _hidePassword,
                decoration: InputDecoration(
                  labelText: 'Password',
                  prefixIcon: const Icon(Icons.lock_outline),
                  suffixIcon: IconButton(
                    icon: Icon(
                      _hidePassword ? Icons.visibility_off : Icons.visibility,
                    ),
                    onPressed: () =>
                        setState(() => _hidePassword = !_hidePassword),
                  ),
                  border: const OutlineInputBorder(),
                ),
              ),
            ),
            SizedBox(
              height: 50,
              child: ElevatedButton(
                onPressed: _loading ? null : _submitEmailAuth,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFFFC107),
                  foregroundColor: Colors.black,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: _loading
                    ? const CircularProgressIndicator(color: Colors.black)
                    : Text(
                        _isLogin ? 'Log In' : 'Create Account',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
              ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 14),
              child: Row(
                children: [
                  Expanded(child: Divider()),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 10),
                    child: Text('OR', style: TextStyle(color: Colors.grey)),
                  ),
                  Expanded(child: Divider()),
                ],
              ),
            ),
            SizedBox(
              height: 50,
              child: ElevatedButton(
                onPressed: _loading ? null : _signInWithGoogle,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: Colors.black87,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _GoogleLogo(),
                    SizedBox(width: 12),
                    Text(
                      'Continue with Google',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 50,
              child: OutlinedButton.icon(
                onPressed: _loading ? null : _openPhoneOtpDialog,
                icon: const Icon(Icons.sms_outlined, color: Color(0xFFFFC107)),
                label: const Text(
                  'Continue with Phone (OTP)',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFFFFC107),
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Color(0xFFFFC107)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class PhoneOtpScreen extends StatefulWidget {
  const PhoneOtpScreen({super.key});

  @override
  State<PhoneOtpScreen> createState() => _PhoneOtpScreenState();
}

class _PhoneOtpScreenState extends State<PhoneOtpScreen> {
  final _phoneCtrl = TextEditingController();
  final _otpCtrl = TextEditingController();
  String? _verificationId;
  bool _loading = false;

  String _formatPhone(String raw) {
    final clean = raw.replaceAll(RegExp(r'[^0-9+]'), '');
    if (clean.startsWith('0')) {
      return '+92${clean.substring(1)}';
    }
    if (!clean.startsWith('+')) {
      return '+92$clean';
    }
    return clean;
  }

  Future<void> _sendOtp() async {
    final phone = _formatPhone(_phoneCtrl.text.trim());
    if (phone.length < 10) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a valid phone number.')),
      );
      return;
    }
    setState(() => _loading = true);
    await FirebaseAuth.instance.verifyPhoneNumber(
      phoneNumber: phone,
      verificationCompleted: (PhoneAuthCredential credential) async {
        await FirebaseAuth.instance.signInWithCredential(credential);
        if (mounted) Navigator.pop(context);
      },
      verificationFailed: (FirebaseAuthException e) {
        if (mounted) {
          setState(() => _loading = false);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('OTP failed: ${e.message}')),
          );
        }
      },
      codeSent: (String verificationId, int? resendToken) {
        if (mounted) {
          setState(() {
            _verificationId = verificationId;
            _loading = false;
          });
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('OTP sent! Check your SMS.')),
          );
        }
      },
      codeAutoRetrievalTimeout: (String verificationId) {
        _verificationId = verificationId;
      },
    );
  }

  Future<void> _verifyOtp() async {
    if (_verificationId == null || _otpCtrl.text.trim().length < 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter the 6-digit OTP code.')),
      );
      return;
    }
    setState(() => _loading = true);
    try {
      final cred = PhoneAuthProvider.credential(
        verificationId: _verificationId!,
        smsCode: _otpCtrl.text.trim(),
      );
      await FirebaseAuth.instance.signInWithCredential(cred);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Invalid OTP: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Phone OTP Sign In')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Enter your mobile number to receive a 6-digit OTP code.',
              style: TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _phoneCtrl,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'Phone Number (e.g. 03001234567)',
                prefixIcon: Icon(Icons.phone),
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            if (_verificationId != null) ...[
              TextField(
                controller: _otpCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: '6-Digit OTP Code',
                  prefixIcon: Icon(Icons.lock_clock),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
            ],
            SizedBox(
              height: 50,
              child: ElevatedButton(
                onPressed: _loading
                    ? null
                    : (_verificationId == null ? _sendOtp : _verifyOtp),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFFFC107),
                  foregroundColor: Colors.black,
                ),
                child: _loading
                    ? const CircularProgressIndicator(color: Colors.black)
                    : Text(
                        _verificationId == null ? 'Send OTP' : 'Verify & Continue',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class CompleteProfileScreen extends StatefulWidget {
  final User user;
  const CompleteProfileScreen({super.key, required this.user});

  @override
  State<CompleteProfileScreen> createState() => _CompleteProfileScreenState();
}

class _CompleteProfileScreenState extends State<CompleteProfileScreen> {
  bool _isDriver = false;
  bool _saving = false;
  late final TextEditingController _nameCtrl;
  late final TextEditingController _phoneCtrl;
  final _cityCtrl = TextEditingController(text: 'Dera Bugti');
  final _addressCtrl = TextEditingController();
  final _carModelCtrl = TextEditingController();
  final _carColorCtrl = TextEditingController();
  final _carPlateCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.user.displayName ?? '');
    _phoneCtrl = TextEditingController(text: widget.user.phoneNumber ?? '');
  }

  Future<void> _saveProfile() async {
    if (_nameCtrl.text.trim().isEmpty ||
        _phoneCtrl.text.trim().isEmpty ||
        _cityCtrl.text.trim().isEmpty ||
        _addressCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please fill all required fields.')),
      );
      return;
    }
    if (_isDriver &&
        (_carModelCtrl.text.trim().isEmpty ||
            _carColorCtrl.text.trim().isEmpty ||
            _carPlateCtrl.text.trim().isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Car model, color, and number plate are required for drivers.'),
        ),
      );
      return;
    }

    setState(() => _saving = true);
    await FirebaseFirestore.instance
        .collection('users')
        .doc(widget.user.uid)
        .set({
      'uid': widget.user.uid,
      'role': _isDriver ? 'driver' : 'passenger',
      'name': _nameCtrl.text.trim(),
      'phone': _phoneCtrl.text.trim(),
      'city': _cityCtrl.text.trim(),
      'address': _addressCtrl.text.trim(),
      'carModel': _isDriver ? _carModelCtrl.text.trim() : '',
      'carColor': _isDriver ? _carColorCtrl.text.trim() : '',
      'carPlate': _isDriver ? _carPlateCtrl.text.trim().toUpperCase() : '',
      'email': widget.user.email ?? '',
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Complete Your Profile'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () => FirebaseAuth.instance.signOut(),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text(
            'Are you signing up as a Passenger or Driver?',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: Color(0xFFFFC107),
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _RoleCard(
                  label: 'Passenger',
                  icon: Icons.person_rounded,
                  selected: !_isDriver,
                  onTap: () => setState(() => _isDriver = false),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _RoleCard(
                  label: 'Driver',
                  icon: Icons.local_taxi_rounded,
                  selected: _isDriver,
                  onTap: () => setState(() => _isDriver = true),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _inputField(_nameCtrl, 'Full Name', Icons.person_outline),
          _inputField(
            _phoneCtrl,
            'Phone / WhatsApp Number',
            Icons.phone,
            keyboard: TextInputType.phone,
          ),
          _inputField(_cityCtrl, 'City', Icons.location_city),
          _inputField(_addressCtrl, 'Address', Icons.home_outlined),
          if (_isDriver) ...[
            _inputField(
              _carModelCtrl,
              'Car Model (e.g. Toyota Corolla)',
              Icons.directions_car,
            ),
            _inputField(
              _carColorCtrl,
              'Car Color (e.g. White)',
              Icons.color_lens_outlined,
            ),
            _inputField(
              _carPlateCtrl,
              'Car Number Plate (e.g. DB-123)',
              Icons.confirmation_number_outlined,
            ),
          ],
          const SizedBox(height: 6),
          SizedBox(
            height: 50,
            child: ElevatedButton(
              onPressed: _saving ? null : _saveProfile,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFFFC107),
                foregroundColor: Colors.black,
              ),
              child: _saving
                  ? const CircularProgressIndicator(color: Colors.black)
                  : const Text(
                      'Save & Continue',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class PassengerHomeScreen extends StatefulWidget {
  final User user;
  final Map<String, dynamic> profile;
  const PassengerHomeScreen({
    super.key,
    required this.user,
    required this.profile,
  });

  @override
  State<PassengerHomeScreen> createState() => _PassengerHomeScreenState();
}

class _PassengerHomeScreenState extends State<PassengerHomeScreen> {
  LatLng _currentLocation = const LatLng(28.6315, 69.1856);
  final _pickupCtrl = TextEditingController();
  final _dropoffCtrl = TextEditingController();
  final _fareCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _fetchLocation();
  }

  Future<void> _fetchLocation() async {
    try {
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.always ||
          perm == LocationPermission.whileInUse) {
        final pos = await Geolocator.getCurrentPosition();
        if (mounted) {
          setState(() {
            _currentLocation = LatLng(pos.latitude, pos.longitude);
          });
        }
      }
    } catch (_) {}
  }

  Future<void> _requestRide() async {
    if (_pickupCtrl.text.trim().isEmpty ||
        _dropoffCtrl.text.trim().isEmpty ||
        _fareCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter pickup, drop-off, and fare.')),
      );
      return;
    }

    await FirebaseFirestore.instance.collection('rides').add({
      'passengerId': widget.user.uid,
      'passengerName': widget.profile['name'] ?? 'Passenger',
      'passengerPhone': widget.profile['phone'] ?? '',
      'passengerCity': widget.profile['city'] ?? '',
      'pickup': _pickupCtrl.text.trim(),
      'dropoff': _dropoffCtrl.text.trim(),
      'fare': _fareCtrl.text.trim(),
      'status': 'open',
      'createdAt': FieldValue.serverTimestamp(),
    });

    _pickupCtrl.clear();
    _dropoffCtrl.clear();
    _fareCtrl.clear();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ride requested! Waiting for drivers.')),
      );
    }
  }

  Future<void> _completeRide(String rideId) async {
    await FirebaseFirestore.instance
        .collection('rides')
        .doc(rideId)
        .update({'status': 'completed'});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const Icon(Icons.person_rounded, size: 22),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('BugtiCab Passenger',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                Text(
                  '${widget.profile['name']} • ${widget.profile['city']}',
                  style: const TextStyle(fontSize: 11, color: Colors.grey),
                ),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.account_circle),
            onPressed: () => _showProfileDialog(context, widget.profile),
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () => FirebaseAuth.instance.signOut(),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          SizedBox(
            height: 170,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: FlutterMap(
                options: MapOptions(
                  initialCenter: _currentLocation,
                  initialZoom: 14,
                ),
                children: [
                  TileLayer(
                    urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'com.example.bugticab',
                  ),
                  MarkerLayer(
                    markers: [
                      Marker(
                        point: _currentLocation,
                        width: 44,
                        height: 44,
                        child: const Icon(
                          Icons.person_pin_circle_rounded,
                          color: Color(0xFFFFC107),
                          size: 42,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _pickupCtrl,
            decoration: const InputDecoration(
              labelText: 'Pickup Location',
              prefixIcon: Icon(Icons.my_location, color: Color(0xFFFFC107)),
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _dropoffCtrl,
            decoration: const InputDecoration(
              labelText: 'Drop-off Location',
              prefixIcon: Icon(Icons.location_on, color: Colors.redAccent),
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _fareCtrl,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Offer Fare (PKR)',
              prefixIcon: Icon(Icons.payments_rounded, color: Colors.greenAccent),
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 48,
            child: ElevatedButton.icon(
              onPressed: _requestRide,
              icon: const Icon(Icons.local_taxi_rounded),
              label: const Text(
                'Request Ride',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFFFC107),
                foregroundColor: Colors.black,
              ),
            ),
          ),
          const SizedBox(height: 18),
          const Text(
            'Your Active Rides',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Color(0xFFFFC107),
            ),
          ),
          const SizedBox(height: 8),
          StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('rides')
                .where('passengerId', isEqualTo: widget.user.uid)
                .snapshots(),
            builder: (context, snapshot) {
              if (!snapshot.hasData) return const SizedBox.shrink();
              final docs = snapshot.data!.docs.where((d) {
                final s = (d.data() as Map<String, dynamic>)['status'];
                return s == 'open' || s == 'accepted';
              }).toList();
              if (docs.isEmpty) {
                return const Text(
                  'No active ride right now.',
                  style: TextStyle(color: Colors.grey),
                );
              }
              return Column(
                children: docs.map((doc) {
                  final data = doc.data() as Map<String, dynamic>;
                  final status = data['status'] ?? 'open';
                  final driverName = data['driverName'] ?? 'Driver';
                  final driverPhone = data['driverPhone'] ?? '';
                  final carModel = data['driverCarModel'] ?? '';
                  final carColor = data['driverCarColor'] ?? '';
                  final carPlate = data['driverCarPlate'] ?? '';
                  return Card(
                    color: const Color(0xFF1E1E1E),
                    margin: const EdgeInsets.only(bottom: 10),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.local_taxi_rounded,
                                  color: Color(0xFFFFC107)),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  '${data['pickup']} -> ${data['dropoff']}',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold),
                                ),
                              ),
                              Text(
                                'PKR ${data['fare']}',
                                style: const TextStyle(
                                  color: Color(0xFFFFC107),
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            status == 'open'
                                ? 'Status: Searching for drivers...'
                                : 'Driver: $driverName ($carColor $carModel • $carPlate)',
                            style: TextStyle(
                              color: status == 'open'
                                  ? Colors.orangeAccent
                                  : Colors.greenAccent,
                            ),
                          ),
                          if (status == 'accepted') ...[
                            const SizedBox(height: 10),
                            _ActionButtons(
                              rideId: doc.id,
                              chatTitle: 'Chat with $driverName',
                              otherPhone: driverPhone,
                              senderName: widget.profile['name'] ?? 'Passenger',
                              onComplete: () => _completeRide(doc.id),
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                }).toList(),
              );
            },
          ),
        ],
      ),
    );
  }
}

class DriverHomeScreen extends StatelessWidget {
  final User user;
  final Map<String, dynamic> profile;
  const DriverHomeScreen({
    super.key,
    required this.user,
    required this.profile,
  });

  Future<void> _acceptRide(String rideId) async {
    await FirebaseFirestore.instance.collection('rides').doc(rideId).update({
      'status': 'accepted',
      'driverId': user.uid,
      'driverName': profile['name'] ?? 'Driver',
      'driverPhone': profile['phone'] ?? '',
      'driverCarModel': profile['carModel'] ?? '',
      'driverCarColor': profile['carColor'] ?? '',
      'driverCarPlate': profile['carPlate'] ?? '',
    });
  }

  Future<void> _completeRide(String rideId) async {
    await FirebaseFirestore.instance
        .collection('rides')
        .doc(rideId)
        .update({'status': 'completed'});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const Icon(Icons.local_taxi_rounded, size: 22),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('BugtiCab Driver',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                Text(
                  '${profile['carColor']} ${profile['carModel']} • ${profile['carPlate']}',
                  style: const TextStyle(fontSize: 11, color: Colors.grey),
                ),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.account_circle),
            onPressed: () => _showProfileDialog(context, profile),
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () => FirebaseAuth.instance.signOut(),
          ),
        ],
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance.collection('rides').snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(
              child: CircularProgressIndicator(color: Color(0xFFFFC107)),
            );
          }
          final docs = snapshot.data!.docs.where((d) {
            final data = d.data() as Map<String, dynamic>;
            final status = data['status'];
            return status == 'open' ||
                (status == 'accepted' && data['driverId'] == user.uid);
          }).toList();

          if (docs.isEmpty) {
            return const Center(
              child: Text(
                'No passenger requests available right now.',
                style: TextStyle(color: Colors.grey),
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(14),
            itemCount: docs.length,
            itemBuilder: (context, index) {
              final doc = docs[index];
              final data = doc.data() as Map<String, dynamic>;
              final status = data['status'] ?? 'open';
              final passengerName = data['passengerName'] ?? 'Passenger';
              final passengerPhone = data['passengerPhone'] ?? '';

              return Card(
                color: const Color(0xFF1E1E1E),
                margin: const EdgeInsets.only(bottom: 10),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: const BoxDecoration(
                              color: Color(0xFFFFC107),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.person_rounded,
                              color: Colors.black,
                              size: 24,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  passengerName,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                  ),
                                ),
                                Text(
                                  '${data['pickup']} -> ${data['dropoff']}',
                                  style: const TextStyle(color: Colors.grey),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            'PKR ${data['fare']}',
                            style: const TextStyle(
                              color: Color(0xFFFFC107),
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (status == 'open')
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: () => _acceptRide(doc.id),
                            icon: const Icon(Icons.check_circle),
                            label: const Text(
                              'Accept Ride',
                              style: TextStyle(fontWeight: FontWeight.bold),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFFFC107),
                              foregroundColor: Colors.black,
                            ),
                          ),
                        )
                      else
                        _ActionButtons(
                          rideId: doc.id,
                          chatTitle: 'Chat with $passengerName',
                          otherPhone: passengerPhone,
                          senderName: profile['name'] ?? 'Driver',
                          onComplete: () => _completeRide(doc.id),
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

void _showProfileDialog(BuildContext context, Map<String, dynamic> profile) {
  final isDriver = profile['role'] == 'driver';
  showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: const Color(0xFF1E1E1E),
      title: Text(
        isDriver ? 'Driver Profile' : 'Passenger Profile',
        style: const TextStyle(color: Color(0xFFFFC107)),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Name: ${profile['name'] ?? ''}'),
          Text('Phone: ${profile['phone'] ?? ''}'),
          Text('City: ${profile['city'] ?? ''}'),
          Text('Address: ${profile['address'] ?? ''}'),
          if (isDriver) ...[
            const SizedBox(height: 6),
            Text('Car Model: ${profile['carModel'] ?? ''}'),
            Text('Car Color: ${profile['carColor'] ?? ''}'),
            Text('Number Plate: ${profile['carPlate'] ?? ''}'),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Close'),
        ),
      ],
    ),
  );
}

Widget _inputField(
  TextEditingController ctrl,
  String label,
  IconData icon, {
  TextInputType keyboard = TextInputType.text,
}) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextField(
      controller: ctrl,
      keyboardType: keyboard,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon),
        border: const OutlineInputBorder(),
      ),
    ),
  );
}

class _RoleCard extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _RoleCard({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFFFC107) : const Color(0xFF1E1E1E),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? const Color(0xFFFFC107) : Colors.grey.shade800,
            width: 1.5,
          ),
        ),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: selected ? Colors.black : const Color(0xFF2C2C2C),
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                size: 34,
                color: selected ? const Color(0xFFFFC107) : Colors.white,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: selected ? Colors.black : Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GoogleLogo extends StatelessWidget {
  const _GoogleLogo();

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: const Size(24, 24),
      painter: _GoogleLogoPainter(),
    );
  }
}

class _GoogleLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    final center = Offset(w / 2, h / 2);
    final radius = w * 0.42;
    final stroke = w * 0.18;

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;

    final rect = Rect.fromCircle(center: center, radius: radius);

    paint.color = const Color(0xFFEA4335);
    canvas.drawArc(rect, -2.55, 1.85, false, paint);

    paint.color = const Color(0xFFFBBC05);
    canvas.drawArc(rect, 2.35, 1.38, false, paint);

    paint.color = const Color(0xFF34A853);
    canvas.drawArc(rect, 0.72, 1.63, false, paint);

    paint.color = const Color(0xFF4285F4);
    canvas.drawArc(rect, -0.05, 0.80, false, paint);

    final barPaint = Paint()
      ..color = const Color(0xFF4285F4)
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;
    canvas.drawLine(
      Offset(w * 0.50, h * 0.50),
      Offset(w * 0.92, h * 0.50),
      barPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _ActionButtons extends StatelessWidget {
  final String rideId;
  final String chatTitle;
  final String otherPhone;
  final String senderName;
  final VoidCallback onComplete;

  const _ActionButtons({
    required this.rideId,
    required this.chatTitle,
    required this.otherPhone,
    required this.senderName,
    required this.onComplete,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        ElevatedButton.icon(
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => ChatScreen(
                  rideId: rideId,
                  title: chatTitle,
                  otherPhone: otherPhone,
                  senderName: senderName,
                ),
              ),
            );
          },
          icon: const Icon(Icons.chat_rounded, size: 18),
          label: const Text('Chat'),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFFFFC107),
            foregroundColor: Colors.black,
          ),
        ),
        ElevatedButton.icon(
          onPressed: () => _launchCall(otherPhone),
          icon: const Icon(Icons.call, size: 18),
          label: const Text('Call'),
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.blueAccent,
            foregroundColor: Colors.white,
          ),
        ),
        ElevatedButton.icon(
          onPressed: () => _launchWhatsApp(otherPhone),
          icon: const Icon(Icons.message, size: 18),
          label: const Text('WhatsApp'),
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.green,
            foregroundColor: Colors.white,
          ),
        ),
        OutlinedButton(
          onPressed: onComplete,
          child: const Text('Complete'),
        ),
      ],
    );
  }
}

class ChatScreen extends StatefulWidget {
  final String rideId;
  final String title;
  final String otherPhone;
  final String senderName;

  const ChatScreen({
    super.key,
    required this.rideId,
    required this.title,
    required this.otherPhone,
    required this.senderName,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _msgCtrl = TextEditingController();
  final _user = FirebaseAuth.instance.currentUser!;

  Future<void> _send() async {
    final text = _msgCtrl.text.trim();
    if (text.isEmpty) return;
    _msgCtrl.clear();
    await FirebaseFirestore.instance
        .collection('rides')
        .doc(widget.rideId)
        .collection('messages')
        .add({
      'senderId': _user.uid,
      'senderName': widget.senderName,
      'text': text,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          IconButton(
            icon: const Icon(Icons.call, color: Colors.blueAccent),
            onPressed: () => _launchCall(widget.otherPhone),
          ),
          IconButton(
            icon: const Icon(Icons.message, color: Colors.greenAccent),
            onPressed: () => _launchWhatsApp(widget.otherPhone),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('rides')
                  .doc(widget.rideId)
                  .collection('messages')
                  .orderBy('createdAt', descending: false)
                  .snapshots(),
              builder: (context, snapshot) {
                if (!snapshot.hasData) {
                  return const Center(
                    child: CircularProgressIndicator(color: Color(0xFFFFC107)),
                  );
                }
                final msgs = snapshot.data!.docs;
                if (msgs.isEmpty) {
                  return const Center(
                    child: Text(
                      'Say hello to start chatting!',
                      style: TextStyle(color: Colors.grey),
                    ),
                  );
                }
                return ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: msgs.length,
                  itemBuilder: (context, index) {
                    final data = msgs[index].data() as Map<String, dynamic>;
                    final isMe = data['senderId'] == _user.uid;
                    return Align(
                      alignment:
                          isMe ? Alignment.centerRight : Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: isMe
                              ? const Color(0xFFFFC107)
                              : const Color(0xFF2A2A2A),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              data['senderName'] ?? '',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: isMe ? Colors.black54 : Colors.grey,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              data['text'] ?? '',
                              style: TextStyle(
                                color: isMe ? Colors.black : Colors.white,
                                fontSize: 15,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _msgCtrl,
                      decoration: const InputDecoration(
                        hintText: 'Type a message...',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: _send,
                    icon: const Icon(Icons.send_rounded),
                    style: IconButton.styleFrom(
                      backgroundColor: const Color(0xFFFFC107),
                      foregroundColor: Colors.black,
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
}

Future<void> _launchCall(String phone) async {
  final clean = phone.replaceAll(RegExp(r'[^0-9+]'), '');
  if (clean.isEmpty) return;
  await launchUrl(Uri.parse('tel:$clean'), mode: LaunchMode.externalApplication);
}

Future<void> _launchWhatsApp(String phone) async {
  var clean = phone.replaceAll(RegExp(r'[^0-9]'), '');
  if (clean.startsWith('0')) {
    clean = '92${clean.substring(1)}';
  }
  if (clean.isEmpty) return;
  await launchUrl(
    Uri.parse('https://wa.me/$clean'),
    mode: LaunchMode.externalApplication,
  );
}
