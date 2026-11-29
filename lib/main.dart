import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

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
      home: const HomeScreen(),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool isDriverMode = false;
  bool isDriverOnline = true;
  String currency = 'PKR';

  final TextEditingController nameController = TextEditingController();
  final TextEditingController pickupController = TextEditingController();
  final TextEditingController dropoffController = TextEditingController();
  final TextEditingController fareController = TextEditingController();

  final CollectionReference ridesRef =
      FirebaseFirestore.instance.collection('rides');

  Future<void> postRide() async {
    if (pickupController.text.isEmpty ||
        dropoffController.text.isEmpty ||
        fareController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pickup, Drop-off aur Kiraya likhein')),
      );
      return;
    }

    await ridesRef.add({
      'passengerName': nameController.text.isEmpty
          ? 'Sawari'
          : nameController.text.trim(),
      'pickup': pickupController.text.trim(),
      'dropoff': dropoffController.text.trim(),
      'fare': fareController.text.trim(),
      'currency': currency,
      'status': 'Pending',
      'counterOffer': '',
      'createdAt': FieldValue.serverTimestamp(),
    });

    pickupController.clear();
    dropoffController.clear();
    fareController.clear();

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
              child: const Icon(Icons.local_taxi, color: Colors.black, size: 22),
            ),
            const SizedBox(width: 10),
            const Text(
              'BugtiCab',
              style: TextStyle(
                color: Color(0xFFFFC107),
                fontWeight: FontWeight.bold,
                fontSize: 22,
              ),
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
          const SizedBox(width: 12),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: const Color(0xFF181E29),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.white12),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() => isDriverMode = false),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        decoration: BoxDecoration(
                          color: !isDriverMode
                              ? const Color(0xFFFFC107)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(10),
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
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        decoration: BoxDecoration(
                          color: isDriverMode
                              ? const Color(0xFFFFC107)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(10),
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
            const SizedBox(height: 16),
            Expanded(
              child: isDriverMode ? buildDriverView() : buildPassengerView(),
            ),
          ],
        ),
      ),
    );
  }

  Widget buildPassengerView() {
    return ListView(
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFF181E29),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white12),
          ),
          child: const Column(
            children: [
              Icon(Icons.public, color: Color(0xFFFFC107), size: 32),
              SizedBox(height: 8),
              Text(
                'Live Firebase Dispatch Active',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
              ),
              SizedBox(height: 4),
              Text(
                'Apna kiraya khud tay karein • Live drivers dekhein',
                style: TextStyle(color: Colors.white54, fontSize: 12),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        buildInputField(nameController, 'Aapka Naam (Optional)', Icons.person),
        const SizedBox(height: 10),
        buildInputField(pickupController, 'Pickup Location', Icons.my_location),
        const SizedBox(height: 10),
        buildInputField(dropoffController, 'Drop-off Destination', Icons.location_on),
        const SizedBox(height: 10),
        buildInputField(
          fareController,
          'Offer Your Fare ($currency)',
          Icons.payments,
          isNumber: true,
        ),
        const SizedBox(height: 14),
        SizedBox(
          width: double.infinity,
          height: 50,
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
        const SizedBox(height: 18),
        const Text(
          'Aapki Live Rides:',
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
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xFF181E29),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white12),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                isDriverOnline
                    ? 'Status: ONLINE (Live Rides)'
                    : 'Status: OFFLINE',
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
        const SizedBox(height: 14),
        if (!isDriverOnline)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(30),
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
              margin: const EdgeInsets.only(bottom: 12),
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
                        data['passengerName'] ?? 'Sawari',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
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
                    const SizedBox(height: 12),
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
                              await ridesRef
                                  .doc(doc.id)
                                  .update({'status': 'Accepted'});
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
    IconData icon, {
    bool isNumber = false,
  }) {
    return TextField(
      controller: controller,
      keyboardType: isNumber ? TextInputType.number : TextInputType.text,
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
