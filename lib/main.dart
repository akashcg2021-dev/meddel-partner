import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  runApp(const MedDelPartnerApp());
}

class MedDelPartnerApp extends StatelessWidget {
  const MedDelPartnerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MedDel Partner',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF0F172A)),
        useMaterial3: true,
      ),
      home: const PartnerDashboardScreen(),
    );
  }
}

class PartnerDashboardScreen extends StatefulWidget {
  const PartnerDashboardScreen({super.key});

  @override
  State<PartnerDashboardScreen> createState() => _PartnerDashboardScreenState();
}

class _PartnerDashboardScreenState extends State<PartnerDashboardScreen> {
  int _tabIndex = 0;

  String _partnerId = 'P-101';
  String _storeName = 'City Care Pharma & Diagnostics (Bejai)';
  String _gstin = '29AAFCC8910K1Z2';
  String _clusterCode = 'MNG-SET-01';

  final Map<String, TextEditingController> _priceControllers = {};
  final Map<String, TextEditingController> _commControllers = {};
  final Map<String, String> _stockStatusMap = {};

  TextEditingController _getPriceCtrl(String orderNo, double est) {
    return _priceControllers.putIfAbsent(
      orderNo,
      () => TextEditingController(text: est.toInt().toString()),
    );
  }

  TextEditingController _getCommCtrl(String orderNo) {
    return _commControllers.putIfAbsent(
      orderNo,
      () => TextEditingController(text: '18'),
    );
  }

  Future<void> _submitQuoteToAdmin(String orderNo, double estBill) async {
    final quotedBill =
        double.tryParse(_getPriceCtrl(orderNo, estBill).text.trim()) ?? estBill;
    final commPct =
        double.tryParse(_getCommCtrl(orderNo).text.trim()) ?? 18.0;
    final stock = _stockStatusMap[orderNo] ?? '100% Full Stock';
    final commRs = (quotedBill * commPct) / 100.0;

    await FirebaseFirestore.instance
        .collection('orders')
        .doc(orderNo)
        .collection('quotes')
        .doc(_partnerId)
        .set({
      'partnerId': _partnerId,
      'storeName': _storeName,
      'gstin': _gstin,
      'clusterCode': _clusterCode,
      'stockStatus': stock,
      'isFullStock': stock.startsWith('100%'),
      'quotedCustomerBill': quotedBill,
      'commissionPct': commPct,
      'commissionRs': commRs,
      'submittedAt': FieldValue.serverTimestamp(),
    });

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Quote ₹${quotedBill.toInt()} (${commPct.toInt()}% Comm) sent to Admin Office!',
        ),
        backgroundColor: const Color(0xFF047857),
      ),
    );
  }

  Future<void> _markPackingReady(String orderNo) async {
    await FirebaseFirestore.instance.collection('orders').doc(orderNo).update({
      'status': 'PACKING_READY',
      'packingReadyAt': FieldValue.serverTimestamp(),
    });
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Marked Packing Ready! Nearest Cluster Rider dispatched.'),
        backgroundColor: Colors.indigo,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0F172A),
        foregroundColor: Colors.white,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _storeName,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
            ),
            Text(
              'GSTIN: $_gstin • Cluster: $_clusterCode',
              style: const TextStyle(fontSize: 11, color: Colors.white70),
            ),
          ],
        ),
        actions: [
          DropdownButton<String>(
            value: _clusterCode,
            dropdownColor: const Color(0xFF1E293B),
            underline: const SizedBox(),
            style: const TextStyle(
              color: Color(0xFF34D399),
              fontWeight: FontWeight.bold,
              fontSize: 12,
            ),
            items: const [
              DropdownMenuItem(value: 'MNG-SET-01', child: Text('MNG-SET-01')),
              DropdownMenuItem(value: 'MNG-SET-02', child: Text('MNG-SET-02')),
              DropdownMenuItem(value: 'MNG-SET-03', child: Text('MNG-SET-03')),
              DropdownMenuItem(value: 'MNG-SET-04', child: Text('MNG-SET-04')),
            ],
            onChanged: (val) {
              if (val != null) {
                setState(() {
                  _clusterCode = val;
                  if (val == 'MNG-SET-04') {
                    _partnerId = 'P-401';
                    _storeName = 'Netravati NABL Labs & Pharma (Thokkottu)';
                    _gstin = '29AABNN5512D1Z4';
                  } else {
                    _partnerId = 'P-101';
                    _storeName = 'City Care Pharma & Diagnostics (Bejai)';
                    _gstin = '29AAFCC8910K1Z2';
                  }
                });
              }
            },
          ),
          const SizedBox(width: 10),
        ],
      ),
      body: IndexedStack(
        index: _tabIndex,
        children: [
          _buildLiveRfqTab(),
          _buildAwardedOrdersTab(),
          _buildEodGstInvoicesTab(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (i) => setState(() => _tabIndex = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.campaign_outlined),
            selectedIcon: Icon(Icons.campaign),
            label: 'Area RFQs',
          ),
          NavigationDestination(
            icon: Icon(Icons.inventory_2_outlined),
            selectedIcon: Icon(Icons.inventory_2),
            label: 'Won & Labs',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long),
            label: 'EOD GST Bills',
          ),
        ],
      ),
    );
  }

  Widget _buildLiveRfqTab() {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('orders')
          .where('clusterCode', isEqualTo: _clusterCode)
          .where('status', isEqualTo: 'BROADCASTED_TO_SET')
          .snapshots(),
      builder: (context, snapshot) {
        final docs = snapshot.data?.docs ?? [];
        if (docs.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Listening for live customer prescriptions & lab orders in $_clusterCode...\nNew area requests appear here immediately.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.black54),
              ),
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.all(14),
          itemCount: docs.length,
          itemBuilder: (context, index) {
            final data = docs[index].data();
            final orderNo = (data['orderNumber'] as String?) ?? docs[index].id;
            final locality = (data['locality'] as String?) ?? '';
            final estTotal = (data['estimatedTotal'] as num?)?.toDouble() ?? 500;
            final items = (data['items'] as List<dynamic>?) ?? [];
            final rxUrl = data['prescriptionUrl'] as String?;

            final priceCtrl = _getPriceCtrl(orderNo, estTotal);
            final commCtrl = _getCommCtrl(orderNo);
            final stockVal = _stockStatusMap[orderNo] ?? '100% Full Stock';

            return Card(
              color: Colors.white,
              margin: const EdgeInsets.only(bottom: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.amber.shade100,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            'NEW RFQ • $locality',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: Colors.amber.shade900,
                            ),
                          ),
                        ),
                        Text(
                          orderNo,
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    if (rxUrl != null && rxUrl.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.all(8),
                        margin: const EdgeInsets.only(bottom: 8),
                        decoration: BoxDecoration(
                          color: Colors.teal.shade50,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Row(
