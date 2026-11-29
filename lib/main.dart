import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
        scaffoldBackgroundColor: const Color(0xFF0F131A),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFFFFC107),
          secondary: Color(0xFFFFC107),
        ),
      ),
      home: const AuthGate(),
    );
  }
}

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  Map<String, String>? savedUser;
  bool loading = true;

  @override
  void initState() {
    super.initState();
    checkSavedLogin();
  }

  Future<void> checkSavedLogin() async {
    final prefs = await SharedPreferences.getInstance();
    final remember = prefs.getBool('rememberMe') ?? false;
    final phone = prefs.getString('userPhone');
    if (remember && phone != null && phone.isNotEmpty) {
      setState(() {
        savedUser = {
          'name': prefs.getString('userName') ?? 'User',
          'phone': phone,
          'role': prefs.getString('userRole') ?? 'Sawari',
          'vehicle': prefs.getString('userVehicle') ?? '',
        };
      });
    }
    setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(color: Color(0xFFFFC107)),
        ),
      );
    }
    if (savedUser != null) {
      return HomeScreen(user: savedUser!);
    }
    return const AuthScreen();
  }
}

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  bool isLogin = true;
  bool rememberMe = true;
  bool hidePassword = true;
  bool isSubmitting = false;
  String selectedRole = 'Sawari';

  final TextEditingController nameCtrl = TextEditingController();
  final TextEditingController phoneCtrl = TextEditingController();
  final TextEditingController passCtrl = TextEditingController();
  final TextEditingController vehicleCtrl = TextEditingController();

  final CollectionReference usersRef =
      FirebaseFirestore.instance.collection('users');

  @override
  void initState() {
    super.initState();
    loadRememberedCredentials();
  }

  Future<void> loadRememberedCredentials() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      phoneCtrl.text = prefs.getString('savedPhone') ?? '';
      passCtrl.text = prefs.getString('savedPass') ?? '';
      rememberMe = prefs.getBool('rememberMe') ?? true;
    });
  }

  Future<void> handleAuth() async {
    final phone = phoneCtrl.text.trim();
    final pass = passCtrl.text.trim();

    if (phone.isEmpty || pass.isEmpty) {
      showMsg('Phone number aur password darj karein');
      return;
    }

    setState(() => isSubmitting = true);

    try {
      final doc = await usersRef.doc(phone).get();

      if (isLogin) {
        if (!doc.exists) {
          showMsg('Yeh number register nahi hai, pehle Sign Up karein');
          setState(() => isSubmitting = false);
          return;
        }
        final data = doc.data() as Map<String, dynamic>;
        if (data['password'] != pass) {
          showMsg('Password ghalat hai! Dobara koshish karein ya Forgot dabayein');
          setState(() => isSubmitting = false);
          return;
        }
        await saveAndEnter({
          'name': data['name'] ?? 'User',
          'phone': phone,
          'role': data['role'] ?? 'Sawari',
          'vehicle': data['vehicle'] ?? '',
        }, pass);
      } else {
        if (nameCtrl.text.trim().isEmpty) {
          showMsg('Apna poora naam likhein');
          setState(() => isSubmitting = false);
          return;
        }
        if (doc.exists) {
          showMsg('Yeh number pehle se register hai, Sign In karein');
          setState(() => isSubmitting = false);
          return;
        }
        final userData = {
          'name': nameCtrl.text.trim(),
          'phone': phone,
          'password': pass,
          'role': selectedRole,
          'vehicle': selectedRole == 'Driver' ? vehicleCtrl.text.trim() : '',
          'createdAt': FieldValue.serverTimestamp(),
        };
        await usersRef.doc(phone).set(userData);
        await saveAndEnter({
          'name': nameCtrl.text.trim(),
          'phone': phone,
          'role': selectedRole,
          'vehicle': selectedRole == 'Driver' ? vehicleCtrl.text.trim() : '',
        }, pass);
      }
    } catch (e) {
      showMsg('Firebase error: Internet ya Firestore Rules check karein');
    }

    if (mounted) setState(() => isSubmitting = false);
  }

  Future<void> saveAndEnter(Map<String, String> user, String pass) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('rememberMe', rememberMe);
    if (rememberMe) {
      await prefs.setString('savedPhone', user['phone']!);
      await prefs.setString('savedPass', pass);
      await prefs.setString('userName', user['name']!);
      await prefs.setString('userPhone', user['phone']!);
      await prefs.setString('userRole', user['role']!);
      await prefs.setString('userVehicle', user['vehicle'] ?? '');
    } else {
      await prefs.remove('savedPhone');
      await prefs.remove('savedPass');
    }

    if (mounted) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => HomeScreen(user: user)),
      );
    }
  }

  void showForgotPasswordDialog() {
    final TextEditingController resetPhoneCtrl =
        TextEditingController(text: phoneCtrl.text);
    final TextEditingController newPassCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF181E29),
        title: const Text(
          'Password Reset (Number se)',
          style: TextStyle(color: Color(0xFFFFC107)),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Apna registered phone number aur naya password likhein:',
              style: TextStyle(color: Colors.white70, fontSize: 13),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: resetPhoneCtrl,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                hintText: 'Phone Number (e.g. 03001234567)',
                prefixIcon: Icon(Icons.phone, color: Color(0xFFFFC107)),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: newPassCtrl,
              decoration: const InputDecoration(
                hintText: 'Naya Password Likhein',
                prefixIcon: Icon(Icons.lock_reset, color: Color(0xFFFFC107)),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFFFC107),
              foregroundColor: Colors.black,
            ),
            onPressed: () async {
              final rPhone = resetPhoneCtrl.text.trim();
              final nPass = newPassCtrl.text.trim();
              if (rPhone.isEmpty || nPass.isEmpty) return;
              final doc = await usersRef.doc(rPhone).get();
              if (!doc.exists) {
                if (ctx.mounted) Navigator.pop(ctx);
                showMsg('Yeh phone number register nahi hai');
                return;
              }
              await usersRef.doc(rPhone).update({'password': nPass});
              phoneCtrl.text = rPhone;
              passCtrl.text = nPass;
              if (ctx.mounted) Navigator.pop(ctx);
              showMsg('Password tabdeel ho gaya! Ab Sign In karein');
            },
            child: const Text('Reset Password'),
          ),
        ],
      ),
    );
  }

  void showMsg(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: const Color(0xFFFFC107),
        content: Text(
          msg,
          style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const SizedBox(height: 20),
            Center(
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFC107),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: const Icon(Icons.local_taxi, color: Colors.black, size: 42),
              ),
            ),
            const SizedBox(height: 12),
            const Center(
              child: Text(
                'BugtiCab',
                style: TextStyle(
                  color: Color(0xFFFFC107),
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const Center(
              child: Text(
                'Apni Sawari • Apna Kiraya • Live Map',
                style: TextStyle(color: Colors.white60, fontSize: 13),
              ),
            ),
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: const Color(0xFF181E29),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() => isLogin = true),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        decoration: BoxDecoration(
                          color: isLogin
                              ? const Color(0xFFFFC107)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Center(
                          child: Text(
                            'Sign In',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: isLogin ? Colors.black : Colors.white70,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() => isLogin = false),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        decoration: BoxDecoration(
                          color: !isLogin
                              ? const Color(0xFFFFC107)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Center(
                          child: Text(
                            'Sign Up',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: !isLogin ? Colors.black : Colors.white70,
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
            if (!isLogin) ...[
              Row(
                children: [
                  Expanded(
                    child: ChoiceChip(
                      label: const Center(child: Text('Sawari (Passenger)')),
                      selected: selectedRole == 'Sawari',
                      selectedColor: const Color(0xFFFFC107),
                      labelStyle: TextStyle(
                        color: selectedRole == 'Sawari'
                            ? Colors.black
                            : Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                      onSelected: (_) => setState(() => selectedRole = 'Sawari'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ChoiceChip(
                      label: const Center(child: Text('Taxi / Bike Driver')),
                      selected: selectedRole == 'Driver',
                      selectedColor: const Color(0xFFFFC107),
                      labelStyle: TextStyle(
                        color: selectedRole == 'Driver'
                            ? Colors.black
                            : Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                      onSelected: (_) => setState(() => selectedRole = 'Driver'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              buildField(nameCtrl, 'Poora Naam', Icons.person),
              const SizedBox(height: 12),
            ],
            buildField(
              phoneCtrl,
              'Phone Number (e.g. 03001234567)',
              Icons.phone,
              type: TextInputType.phone,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: passCtrl,
              obscureText: hidePassword,
              decoration: InputDecoration(
                hintText: 'Password',
                prefixIcon: const Icon(Icons.lock, color: Color(0xFFFFC107)),
                suffixIcon: IconButton(
                  icon: Icon(
                    hidePassword ? Icons.visibility_off : Icons.visibility,
                    color: Colors.white54,
                  ),
                  onPressed: () => setState(() => hidePassword = !hidePassword),
                ),
                filled: true,
                fillColor: const Color(0xFF181E29),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            if (!isLogin && selectedRole == 'Driver') ...[
              const SizedBox(height: 12),
              buildField(
                vehicleCtrl,
                'Gaari / Bike Model aur Number (e.g. Alto LEA-123)',
                Icons.directions_car,
              ),
            ],
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Checkbox(
                      value: rememberMe,
                      activeColor: const Color(0xFFFFC107),
                      checkColor: Colors.black,
                      onChanged: (v) => setState(() => rememberMe = v ?? true),
                    ),
                    const Text('Remember Password', style: TextStyle(fontSize: 13)),
                  ],
                ),
                if (isLogin)
                  TextButton(
                    onPressed: showForgotPasswordDialog,
                    child: const Text(
                      'Forgot Password?',
                      style: TextStyle(
                        color: Color(0xFFFFC107),
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            SizedBox(
              height: 50,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFFFC107),
                  foregroundColor: Colors.black,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: isSubmitting ? null : handleAuth,
                child: Text(
                  isSubmitting
                      ? 'Intezar Karein...'
                      : (isLogin ? 'Sign In' : 'Create Account'),
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget buildField(
    TextEditingController ctrl,
    String hint,
    IconData icon, {
    TextInputType type = TextInputType.text,
  }) {
    return TextField(
      controller: ctrl,
      keyboardType: type,
      decoration: InputDecoration(
        hintText: hint,
        prefixIcon: Icon(icon, color: const Color(0xFFFFC107)),
        filled: true,
        fillColor: const Color(0xFF181E29),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }
}

class HomeScreen extends StatefulWidget {
  final Map<String, String> user;
  const HomeScreen({super.key, required this.user});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late bool isDriverMode;
  bool isDriverOnline = true;
  String currency = 'PKR';
  bool selectingPickupOnMap = true;

  LatLng currentCenter = const LatLng(28.6499, 69.1815); // Sui / Balochistan default
  LatLng? pickupLatLng;
  LatLng? dropoffLatLng;
  final MapController mapController = MapController();

  final TextEditingController pickupController = TextEditingController();
  final TextEditingController dropoffController = TextEditingController();
  final TextEditingController fareController = TextEditingController(text: '300');

  final CollectionReference ridesRef =
      FirebaseFirestore.instance.collection('rides');

  @override
  void initState() {
    super.initState();
    isDriverMode = widget.user['role'] == 'Driver';
    fetchCurrentGPS();
  }

  Future<void> fetchCurrentGPS() async {
    try {
      LocationPermission perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.whileInUse ||
          perm == LocationPermission.always) {
        final pos = await Geolocator.getCurrentPosition();
        setState(() {
          currentCenter = LatLng(pos.latitude, pos.longitude);
          pickupLatLng = currentCenter;
          if (pickupController.text.isEmpty) {
            pickupController.text =
                'My GPS (${pos.latitude.toStringAsFixed(4)}, ${pos.longitude.toStringAsFixed(4)})';
          }
        });
        mapController.move(currentCenter, 14.5);
      }
    } catch (_) {}
  }

  void adjustFare(int delta) {
    final current = int.tryParse(fareController.text.trim()) ?? 200;
    final updated = (current + delta) < 50 ? 50 : (current + delta);
    setState(() {
      fareController.text = updated.toString();
    });
  }

  Future<void> postRide() async {
    if (pickupController.text.isEmpty ||
        dropoffController.text.isEmpty ||
        fareController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pickup, Drop-off aur apna kiraya likhein')),
      );
      return;
    }

    await ridesRef.add({
      'passengerName': widget.user['name'] ?? 'Sawari',
      'passengerPhone': widget.user['phone'] ?? '',
      'pickup': pickupController.text.trim(),
      'dropoff': dropoffController.text.trim(),
      'fare': fareController.text.trim(),
      'currency': currency,
      'status': 'Pending',
      'counterOffer': '',
      'driverName': '',
      'driverPhone': '',
      'createdAt': FieldValue.serverTimestamp(),
    });

    dropoffController.clear();

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: Color(0xFFFFC107),
          content: Text(
            'Ride Request Live Bhej Di Gayi Hai!',
            style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
          ),
        ),
      );
    }
  }

  void showCounterDialog(String docId, String currentFare) {
    final TextEditingController counterCtrl =
        TextEditingController(text: currentFare);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1A202C),
        title: const Text('Apna Kiraya Offer Karein'),
        content: TextField(
          controller: counterCtrl,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            hintText: 'Naya kiraya ($currency)',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFFFC107),
              foregroundColor: Colors.black,
            ),
            onPressed: () async {
              if (counterCtrl.text.isNotEmpty) {
                await ridesRef.doc(docId).update({
                  'status': 'Counter Offer: $currency ${counterCtrl.text.trim()}',
                  'counterOffer': counterCtrl.text.trim(),
                  'driverName': widget.user['name'] ?? 'Driver',
                  'driverPhone': widget.user['phone'] ?? '',
                });
              }
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Send Offer'),
          ),
        ],
      ),
    );
  }

  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('rememberMe', false);
    if (mounted) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const AuthScreen()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF0F131A),
        elevation: 0,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: const Color(0xFFFFC107),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.local_taxi, color: Colors.black, size: 20),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'BugtiCab',
                  style: TextStyle(
                    color: Color(0xFFFFC107),
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
                Text(
                  '${widget.user['name']} (${widget.user['phone']})',
                  style: const TextStyle(color: Colors.white60, fontSize: 11),
                ),
              ],
            ),
          ],
        ),
        actions: [
          DropdownButton<String>(
            value: currency,
            dropdownColor: const Color(0xFF1A202C),
            underline: const SizedBox(),
            style: const TextStyle(
              color: Color(0xFFFFC107),
              fontWeight: FontWeight.bold,
            ),
            items: ['PKR', 'USD', 'AED', 'SAR']
                .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                .toList(),
            onChanged: (val) {
              if (val != null) setState(() => currency = val);
            },
          ),
          IconButton(
            icon: const Icon(Icons.logout, color: Colors.redAccent),
            onPressed: logout,
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: const Color(0xFF181E29),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white12),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() => isDriverMode = false),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          color: !isDriverMode
                              ? const Color(0xFFFFC107)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Center(
                          child: Text(
                            'Passenger Mode',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: !isDriverMode ? Colors.black : Colors.white70,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() => isDriverMode = true),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          color: isDriverMode
                              ? const Color(0xFFFFC107)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Center(
                          child: Text(
                            'Driver Mode',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: isDriverMode ? Colors.black : Colors.white70,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: isDriverMode ? buildDriverView() : buildPassengerView(),
            ),
          ],
        ),
      ),
    );
  }

  Widget buildLiveMapWidget() {
    return Container(
      height: 200,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFFFC107), width: 1.5),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          FlutterMap(
            mapController: mapController,
            options: MapOptions(
              initialCenter: currentCenter,
              initialZoom: 14.0,
              onTap: (tapPos, point) {
                setState(() {
                  if (selectingPickupOnMap) {
                    pickupLatLng = point;
                    pickupController.text =
                        'Pin (${point.latitude.toStringAsFixed(4)}, ${point.longitude.toStringAsFixed(4)})';
                  } else {
                    dropoffLatLng = point;
                    dropoffController.text =
                        'Drop (${point.latitude.toStringAsFixed(4)}, ${point.longitude.toStringAsFixed(4)})';
                  }
                });
              },
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.example.bugticab',
              ),
              MarkerLayer(
                markers: [
                  if (pickupLatLng != null)
                    Marker(
                      point: pickupLatLng!,
                      width: 40,
                      height: 40,
                      child: const Icon(
                        Icons.my_location,
                        color: Colors.green,
                        size: 32,
                      ),
                    ),
                  if (dropoffLatLng != null)
                    Marker(
                      point: dropoffLatLng!,
                      width: 40,
                      height: 40,
                      child: const Icon(
                        Icons.location_on,
                        color: Colors.red,
                        size: 36,
                      ),
                    ),
                ],
              ),
            ],
          ),
          Positioned(
            top: 8,
            left: 8,
            child: GestureDetector(
              onTap: () =>
                  setState(() => selectingPickupOnMap = !selectingPickupOnMap),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.black87,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  selectingPickupOnMap
                      ? 'Map Tap: Pickup Select Ho Raha Hai'
                      : 'Map Tap: Drop-off Select Ho Raha Hai',
                  style: const TextStyle(
                    color: Color(0xFFFFC107),
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            bottom: 8,
            right: 8,
            child: FloatingActionButton.small(
              backgroundColor: const Color(0xFFFFC107),
              onPressed: fetchCurrentGPS,
              child: const Icon(Icons.gps_fixed, color: Colors.black),
            ),
          ),
        ],
      ),
    );
  }

  Widget buildPassengerView() {
    return ListView(
      children: [
        buildLiveMapWidget(),
        const SizedBox(height: 10),
        buildInputField(pickupController, 'Pickup Location (ya Map par tap karein)', Icons.my_location),
        const SizedBox(height: 8),
        buildInputField(dropoffController, 'Drop-off Destination (ya Map par tap karein)', Icons.location_on),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: const Color(0xFF181E29),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Apni Marzi Ka Kiraya Likhein (Flexible Fare):',
                style: TextStyle(
                  color: Color(0xFFFFC107),
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white12,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(55, 45),
                    ),
                    onPressed: () => adjustFare(-50),
                    child: const Text('-50'),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: fareController,
                      keyboardType: TextInputType.number,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFFFFC107),
                      ),
                      decoration: InputDecoration(
                        prefixText: '$currency ',
                        filled: true,
                        fillColor: const Color(0xFF0F131A),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white12,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(55, 45),
                    ),
                    onPressed: () => adjustFare(50),
                    child: const Text('+50'),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          height: 48,
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFFFC107),
              foregroundColor: Colors.black,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: postRide,
            child: const Text(
              'Find Drivers (Live)',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
          ),
        ),
        const SizedBox(height: 14),
        const Text(
          'Live Rides & Driver Offers:',
          style: TextStyle(
            color: Color(0xFFFFC107),
            fontWeight: FontWeight.bold,
            fontSize: 15,
          ),
        ),
        const SizedBox(height: 8),
        buildLiveRidesList(isDriver: false),
      ],
    );
  }

  Widget buildDriverView() {
    return ListView(
      children: [
        buildLiveMapWidget(),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: const Color(0xFF181E29),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white12),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                isDriverOnline ? 'Status: ONLINE (Live)' : 'Status: OFFLINE',
                style: TextStyle(
                  color: isDriverOnline ? Colors.greenAccent : Colors.grey,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Switch(
                value: isDriverOnline,
                activeColor: const Color(0xFFFFC107),
                onChanged: (val) => setState(() => isDriverOnline = val),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        if (!isDriverOnline)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Rides dekhne ke liye Online switch on karein',
                style: TextStyle(color: Colors.white54),
              ),
            ),
          )
        else
          buildLiveRidesList(isDriver: true),
      ],
    );
  }

  Widget buildLiveRidesList({required bool isDriver}) {
    return StreamBuilder<QuerySnapshot>(
      stream: ridesRef.orderBy('createdAt', descending: true).snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Text(
            'Firebase Rules check karein (Test mode on karein)',
            style: TextStyle(color: Colors.redAccent),
          );
        }
        if (!snapshot.hasData) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: CircularProgressIndicator(color: Color(0xFFFFC107)),
            ),
          );
        }

        final docs = snapshot.data!.docs;
        if (docs.isEmpty) {
          return const Padding(
            padding: EdgeInsets.all(20),
            child: Center(
              child: Text(
                'Abhi koi live ride nahi hai',
                style: TextStyle(color: Colors.white54),
              ),
            ),
          );
        }

        return Column(
          children: docs.map((doc) {
            final data = doc.data() as Map<String, dynamic>;
            final status = data['status'] ?? 'Pending';
            final cur = data['currency'] ?? 'PKR';
            final fare = data['fare'] ?? '0';

            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFF181E29),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.white12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${data['passengerName'] ?? 'Sawari'} (${data['passengerPhone'] ?? ''})',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                      Text(
                        '$cur $fare',
                        style: const TextStyle(
                          color: Color(0xFFFFC107),
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'From: ${data['pickup']}',
                    style: const TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                  Text(
                    'To: ${data['dropoff']}',
                    style: const TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Status: $status',
                    style: TextStyle(
                      color: status == 'Accepted'
                          ? Colors.greenAccent
                          : const Color(0xFFFFC107),
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (isDriver) ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFFFC107),
                              foregroundColor: Colors.black,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(20),
                              ),
                            ),
                            onPressed: () async {
                              await ridesRef.doc(doc.id).update({
                                'status': 'Accepted',
                                'driverName': widget.user['name'] ?? 'Driver',
                                'driverPhone': widget.user['phone'] ?? '',
                              });
                            },
                            child: const Text(
                              'Accept Fare',
                              style: TextStyle(fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFFFFC107),
                              side: const BorderSide(color: Color(0xFFFFC107)),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(20),
                              ),
                            ),
                            onPressed: () => showCounterDialog(doc.id, fare),
                            child: const Text('Counter Offer'),
                          ),
                        ),
                      ],
                    ),
                  ] else if (status.toString().startsWith('Counter Offer')) ...[
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.greenAccent,
                          foregroundColor: Colors.black,
                        ),
                        onPressed: () async {
                          await ridesRef.doc(doc.id).update({
                            'fare': data['counterOffer'] ?? fare,
                            'status': 'Accepted',
                          });
                        },
                        child: const Text(
                          'Accept Driver Offer',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            );
          }).toList(),
        );
      },
    );
  }

  Widget buildInputField(
    TextEditingController controller,
    String hint,
    IconData icon,
  ) {
    return TextField(
      controller: controller,
      decoration: InputDecoration(
        hintText: hint,
        prefixIcon: Icon(icon, color: const Color(0xFFFFC107)),
        filled: true,
        fillColor: const Color(0xFF181E29),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }
}
