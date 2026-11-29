import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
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
          return HomeScreen(user: snapshot.data!);
        }
        return const LoginScreen();
      },
    );
  }
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  bool _loading = false;

  Future<void> _signInWithGoogle() async {
    setState(() => _loading = true);
    try {
      await FirebaseAuth.instance.signInWithProvider(GoogleAuthProvider());
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Sign-in failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: const Color(0xFF1E1E1E),
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFFFFC107), width: 2),
                ),
                child: const Icon(
                  Icons.local_taxi_rounded,
                  size: 72,
                  color: Color(0xFFFFC107),
                ),
              ),
              const SizedBox(height: 24),
              const Text(
                'BugtiCab',
                style: TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFFFFC107),
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Fast, Safe & Direct Ride Booking',
                style: TextStyle(color: Colors.grey, fontSize: 15),
              ),
              const SizedBox(height: 40),
              SizedBox(
                width: double.infinity,
                height: 54,
                child: ElevatedButton(
                  onPressed: _loading ? null : _signInWithGoogle,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: Colors.black87,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: _loading
                      ? const CircularProgressIndicator(color: Colors.black)
                      : const Row(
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
            ],
          ),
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

class HomeScreen extends StatefulWidget {
  final User user;
  const HomeScreen({super.key, required this.user});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _isDriver = false;
  String _phone = '';
  LatLng _currentLocation = const LatLng(28.6315, 69.1856);

  final _pickupCtrl = TextEditingController();
  final _dropoffCtrl = TextEditingController();
  final _fareCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadPhone();
    _fetchLocation();
  }

  Future<void> _loadPhone() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString('user_phone') ?? '';
    setState(() => _phone = saved);
    if (saved.isEmpty && mounted) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _askPhoneDialog());
    }
  }

  Future<void> _savePhone(String value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('user_phone', value.trim());
    setState(() => _phone = value.trim());
  }

  Future<void> _askPhoneDialog() async {
    final ctrl = TextEditingController(text: _phone);
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E1E),
        title: const Text(
          'Your Phone / WhatsApp',
          style: TextStyle(color: Color(0xFFFFC107)),
        ),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.phone,
          decoration: const InputDecoration(
            hintText: '03XXXXXXXXX',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          ElevatedButton(
            onPressed: () async {
              if (ctrl.text.trim().isNotEmpty) {
                await _savePhone(ctrl.text);
                if (ctx.mounted) Navigator.pop(ctx);
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFFFC107),
              foregroundColor: Colors.black,
            ),
            child: const Text('Save'),
          ),
        ],
      ),
    );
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
    if (_phone.isEmpty) {
      await _askPhoneDialog();
      if (_phone.isEmpty) return;
    }

    await FirebaseFirestore.instance.collection('rides').add({
      'passengerId': widget.user.uid,
      'passengerName': widget.user.displayName ?? 'Passenger',
      'passengerEmail': widget.user.email ?? '',
      'passengerPhone': _phone,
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

  Future<void> _acceptRide(String rideId) async {
    if (_phone.isEmpty) {
      await _askPhoneDialog();
      if (_phone.isEmpty) return;
    }
    await FirebaseFirestore.instance.collection('rides').doc(rideId).update({
      'status': 'accepted',
      'driverId': widget.user.uid,
      'driverName': widget.user.displayName ?? 'Driver',
      'driverEmail': widget.user.email ?? '',
      'driverPhone': _phone,
    });
  }

  Future<void> _completeRide(String rideId) async {
    await FirebaseFirestore.instance.collection('rides').doc(rideId).update({
      'status': 'completed',
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('BugtiCab', style: TextStyle(fontWeight: FontWeight.bold)),
            Text(
              widget.user.email ?? '',
              style: const TextStyle(fontSize: 11, color: Colors.grey),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.phone_android),
            tooltip: 'Update Phone',
            onPressed: _askPhoneDialog,
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Sign Out',
            onPressed: () => FirebaseAuth.instance.signOut(),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: _RoleButton(
                    label: 'Passenger',
                    icon: Icons.person_rounded,
                    selected: !_isDriver,
                    onTap: () => setState(() => _isDriver = false),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _RoleButton(
                    label: 'Driver',
                    icon: Icons.local_taxi_rounded,
                    selected: _isDriver,
                    onTap: () => setState(() => _isDriver = true),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _isDriver ? _buildDriverView() : _buildPassengerView(),
          ),
        ],
      ),
    );
  }

  Widget _buildPassengerView() {
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 12),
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
                  userAgentPackageName: 'com.bugticab.app',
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
        const SizedBox(height: 16),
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
                final driverPhone = data['driverPhone'] ?? '';
                final driverName = data['driverName'] ?? 'Driver';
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
                                style: const TextStyle(fontWeight: FontWeight.bold),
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
                              : 'Driver: $driverName',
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
    );
  }

  Widget _buildDriverView() {
    return StreamBuilder<QuerySnapshot>(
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
              (status == 'accepted' && data['driverId'] == widget.user.uid);
        }).toList();

        if (docs.isEmpty) {
          return const Center(
            child: Text(
              'No ride requests available right now.',
              style: TextStyle(color: Colors.grey),
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.symmetric(horizontal: 12),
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
                        onComplete: () => _completeRide(doc.id),
                      ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _RoleButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _RoleButton({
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
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFFFC107) : const Color(0xFF1E1E1E),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? const Color(0xFFFFC107) : Colors.grey.shade800,
            width: 1.5,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: selected ? Colors.black : const Color(0xFF2C2C2C),
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                size: 28,
                color: selected ? const Color(0xFFFFC107) : Colors.white,
              ),
            ),
            const SizedBox(width: 10),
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

class _ActionButtons extends StatelessWidget {
  final String rideId;
  final String chatTitle;
  final String otherPhone;
  final VoidCallback onComplete;

  const _ActionButtons({
    required this.rideId,
    required this.chatTitle,
    required this.otherPhone,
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

  const ChatScreen({
    super.key,
    required this.rideId,
    required this.title,
    required this.otherPhone,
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
      'senderName': _user.displayName ?? 'User',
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
