import 'package:flutter/material.dart';

void main() => runApp(const BugtiCabApp());

class BugtiCabApp extends StatelessWidget {
  const BugtiCabApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'BugtiCab',
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF0D0F14),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFFFFC107),
          secondary: Color(0xFFFFD54F),
          surface: Color(0xFF171B24),
        ),
      ),
      home: const BugtiCabHome(),
    );
  }
}

class BugtiCabHome extends StatefulWidget {
  const BugtiCabHome({super.key});

  @override
  State<BugtiCabHome> createState() => _BugtiCabHomeState();
}

class _BugtiCabHomeState extends State<BugtiCabHome> {
  bool isDriverMode = false;
  bool isDriverOnline = true;
  String selectedCurrency = 'PKR';
  bool rideRequested = false;
  Map<String, dynamic>? acceptedDriver;

  final TextEditingController pickupCtrl = TextEditingController();
  final TextEditingController dropoffCtrl = TextEditingController();
  final TextEditingController fareCtrl = TextEditingController();

  final List<String> currencies = ['PKR', 'USD', 'AED', 'GBP', 'EUR'];

  final List driverOffers = [


    {
      'name': 'Kamran Khan',
      'car': 'Toyota Corolla GLi • White',
      'plate': 'BGT-412',
      'rating': '4.9',
      'eta': '3 min',
      'multiplier': 1.0,
    },
    {
      'name': 'Tariq Mahmood',
      'car': 'Honda Civic • Silver',
      'plate': 'QTA-889',
      'rating': '4.8',
      'eta': '5 min',
      'multiplier': 1.15,
    },
    {
      'name': 'Bilal Ahmed',
      'car': 'Suzuki Alto VXR • Grey',
      'plate': 'KHI-204',
      'rating': '4.7',
      'eta': '2 min',
      'multiplier': 0.9,
    },
  ];

  final List> liveRequests = [

    {
      'passenger': 'Zeeshan Ali',
      'pickup': 'Central City Plaza',
      'dropoff': 'International Airport Terminal 1',
      'distance': '8.4 km',
      'fare': 650,
      'status': 'Pending',
    },
    {
      'passenger': 'Sara Baloch',
      'pickup': 'Grand Avenue Mall',
      'dropoff': 'University Main Gate',
      'distance': '4.2 km',
      'fare': 350,
      'status': 'Pending',
    },
  ];

  @override
  void dispose() {
    pickupCtrl.dispose();
    dropoffCtrl.dispose();
    fareCtrl.dispose();
    super.dispose();
  }

  void _requestRide() {
    if (pickupCtrl.text.trim().isEmpty ||
        dropoffCtrl.text.trim().isEmpty ||
        fareCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter pickup, destination, and your offer fare.'),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }
    setState(() {
      rideRequested = true;
      acceptedDriver = null;
    });
  }

  void _showCounterOfferDialog(int index) {
    final TextEditingController counterCtrl = TextEditingController(
      text: liveRequests[index]['fare'].toString(),
    );
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF171B24),
        title: const Text('Send Your Fare Offer'),
        content: TextField(
          controller: counterCtrl,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText: 'Offer Amount ($selectedCurrency)',
            border: const OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFFFC107),
              foregroundColor: Colors.black,
            ),
            onPressed: () {
              final val = int.tryParse(counterCtrl.text.trim());
              if (val != null && val > 0) {
                setState(() {
                  liveRequests[index]['fare'] = val;
                  liveRequests[index]['status'] = 'Offer Sent ($selectedCurrency $val)';
                });
              }
              Navigator.pop(ctx);
            },
            child: const Text('Send Offer'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final double baseFare = double.tryParse(fareCtrl.text.trim()) ?? 500;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF141821),
        elevation: 0,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: const Color(0xFFFFC107),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.local_taxi, color: Colors.black, size: 22),
            ),
            const SizedBox(width: 10),
            const Text(
              'BugtiCab',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                letterSpacing: 0.5,
                color: Color(0xFFFFD54F),
              ),
            ),
          ],
        ),
        actions: [
          DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: selectedCurrency,
              dropdownColor: const Color(0xFF171B24),
              icon: const Icon(Icons.arrow_drop_down, color: Color(0xFFFFC107)),
              items: currencies
                  .map((c) => DropdownMenuItem(
                        value: c,
                        child: Text(c,
                            style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Color(0xFFFFD54F))),
                      ))
                  .toList(),
              onChanged: (val) {
                if (val != null) setState(() => selectedCurrency = val);
              },
            ),
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: Column(
        children: [
          Container(
            margin: const EdgeInsets.all(14),
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: const Color(0xFF171B24),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0x33FFC107)),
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
          Expanded(
            child: isDriverMode
                ? _buildDriverView()
                : _buildPassengerView(baseFare),
          ),
        ],
      ),
    );
  }

  Widget _buildPassengerView(double baseFare) {
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      children: [
        Container(
          height: 130,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF1E2430), Color(0xFF12161F)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0x44FFC107)),
          ),
          child: const Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.public, color: Color(0xFFFFC107), size: 36),
                SizedBox(height: 6),
                Text(
                  'Global GPS Dispatch Active',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
                Text(
                  'Set your own fare • Choose your driver',
                  style: TextStyle(color: Colors.white60, fontSize: 12),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        if (acceptedDriver != null) ...[
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF1A2218),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.greenAccent),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'RIDE CONFIRMED',
                  style: TextStyle(
                    color: Colors.greenAccent,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '${acceptedDriver!['name']} (${acceptedDriver!['rating']} ★)',
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.bold),
                ),
                Text(
                  '${acceptedDriver!['car']} • Plate: ${acceptedDriver!['plate']}',
                  style: const TextStyle(color: Colors.white70),
                ),
                const SizedBox(height: 8),
                Text(
                  'Agreed Fare: $selectedCurrency ${acceptedDriver!['finalFare']} • Arriving in ${acceptedDriver!['eta']}',
                  style: const TextStyle(
                      color: Color(0xFFFFD54F), fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: () {
                      setState(() {
                        acceptedDriver = null;
                        rideRequested = false;
                      });
                    },
                    child: const Text('Complete / Book Another Ride'),
                  ),
                ),
              ],
            ),
          ),
        ] else ...[
          _inputField(pickupCtrl, 'Pickup Location', Icons.my_location),
          const SizedBox(height: 12),
          _inputField(dropoffCtrl, 'Drop-off Destination', Icons.location_on),
          const SizedBox(height: 12),
          _inputField(
            fareCtrl,
            'Offer Your Fare ($selectedCurrency)',
            Icons.payments_outlined,
            isNumber: true,
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 52,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFFFC107),
                foregroundColor: Colors.black,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: _requestRide,
              child: const Text(
                'Find Drivers',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
        if (rideRequested && acceptedDriver == null) ...[
          const SizedBox(height: 20),
          const Text(
            'Incoming Driver Offers',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Color(0xFFFFD54F),
            ),
          ),
          const SizedBox(height: 10),
          ...driverOffers.map((driver) {
            final int offerPrice = (baseFare * driver['multiplier']).round();
            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFF171B24),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0x33FFC107)),
              ),
              child: Row(
                children: [
                  const CircleAvatar(
                    backgroundColor: Color(0xFFFFC107),
                    child: Icon(Icons.person, color: Colors.black),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${driver['name']}  •  ${driver['rating']} ★',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        Text(
                          driver['car'],
                          style: const TextStyle(
                              color: Colors.white60, fontSize: 12),
                        ),
                        Text(
                          'ETA: ${driver['eta']}',
                          style: const TextStyle(
                              color: Colors.greenAccent, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '$selectedCurrency $offerPrice',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                          color: Color(0xFFFFD54F),
                        ),
                      ),
                      const SizedBox(height: 6),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFFFC107),
                          foregroundColor: Colors.black,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 6),
                        ),
                        onPressed: () {
                          setState(() {
                            acceptedDriver = {
                              ...driver,
                              'finalFare': offerPrice,
                            };
                          });
                        },
                        child: const Text('Accept',
                            style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                ],
              ),
            );
          }),
        ],
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _buildDriverView() {
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: const Color(0xFF171B24),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0x33FFC107)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                isDriverOnline ? 'Status: ONLINE (Receiving Rides)' : 'Status: OFFLINE',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: isDriverOnline ? Colors.greenAccent : Colors.white54,
                ),
              ),
              Switch(
                value: isDriverOnline,
                activeColor: const Color(0xFFFFC107),
                onChanged: (v) => setState(() => isDriverOnline = v),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (!isDriverOnline)
          const Padding(
            padding: EdgeInsets.only(top: 40),
            child: Center(
              child: Text(
                'Go Online to view nearby passenger ride requests.',
                style: TextStyle(color: Colors.white60),
              ),
            ),
          )
        else
          ...List.generate(liveRequests.length, (i) {
            final req = liveRequests[i];
            return Container(
              margin: const EdgeInsets.only(bottom: 14),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFF171B24),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0x33FFC107)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        req['passenger'],
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                      Text(
                        '$selectedCurrency ${req['fare']}',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 17,
                          color: Color(0xFFFFD54F),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text('From: ${req['pickup']}',
                      style: const TextStyle(color: Colors.white70)),
                  Text('To: ${req['dropoff']} (${req['distance']})',
                      style: const TextStyle(color: Colors.white70)),
                  const SizedBox(height: 8),
                  Text(
                    'Status: ${req['status']}',
                    style: const TextStyle(
                        color: Colors.greenAccent, fontSize: 12),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFFFC107),
                            foregroundColor: Colors.black,
                          ),
                          onPressed: () {
                            setState(() {
                              liveRequests[i]['status'] = 'Accepted';
                            });
                          },
                          child: const Text('Accept Fare',
                              style: TextStyle(fontWeight: FontWeight.bold)),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => _showCounterOfferDialog(i),
                          child: const Text('Counter Offer'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          }),
      ],
    );
  }

  Widget _inputField(
    TextEditingController ctrl,
    String hint,
    IconData icon, {
    bool isNumber = false,
  }) {
    return TextField(
      controller: ctrl,
      keyboardType: isNumber ? TextInputType.number : TextInputType.text,
      decoration: InputDecoration(
        filled: true,
        fillColor: const Color(0xFF171B24),
        prefixIcon: Icon(icon, color: const Color(0xFFFFC107)),
        hintText: hint,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }
}
