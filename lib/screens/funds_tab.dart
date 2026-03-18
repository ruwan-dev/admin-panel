import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:intl/intl.dart';

class FundsTab extends StatefulWidget {
  const FundsTab({super.key});

  @override
  State<FundsTab> createState() => _FundsTabState();
}

class _FundsTabState extends State<FundsTab> {
  late FirebaseFirestore _firestore;

  @override
  void initState() {
    super.initState();
    _initializeFirestore();
  }

  void _initializeFirestore() {
    try {
      _firestore = FirebaseFirestore.instanceFor(app: Firebase.app('FinanceProject'));
    } catch (e) {
      debugPrint("Firebase FinanceProject error: $e");
    }
  }

  void _showTransactionDialog(String fundName, bool isAdding) {
    final amountCtrl = TextEditingController();
    final noteCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1E293B),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(isAdding ? "Add to $fundName" : "Withdraw from $fundName", 
            style: const TextStyle(color: Colors.white, fontSize: 18)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: amountCtrl,
              keyboardType: TextInputType.number,
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(labelText: "Amount (LKR)", labelStyle: TextStyle(color: Color(0xFF38BDF8))),
            ),
            TextField(
              controller: noteCtrl,
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(labelText: "Note", labelStyle: TextStyle(color: Colors.white54)),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancel", style: TextStyle(color: Colors.white54))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: isAdding ? Colors.greenAccent : Colors.redAccent),
            onPressed: () async {
              double amt = double.tryParse(amountCtrl.text) ?? 0;
              if (amt > 0) {
                await _updateFundBalance(fundName, isAdding ? amt : -amt, noteCtrl.text);
                if (mounted) Navigator.pop(context);
              }
            },
            child: Text(isAdding ? "Deposit" : "Withdraw", style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  Future<void> _updateFundBalance(String fundName, double change, String note) async {
    final fundRef = _firestore.collection('funds').doc(fundName);
    
    await _firestore.runTransaction((transaction) async {
      DocumentSnapshot snapshot = await transaction.get(fundRef);
      double currentBalance = 0;
      if (snapshot.exists) {
        currentBalance = (snapshot.get('balance') as num).toDouble();
      }
      transaction.set(fundRef, {'balance': currentBalance + change});
      
      // Log transaction
      _firestore.collection('fund_transactions').add({
        'fundName': fundName,
        'amount': change,
        'note': note,
        'date': DateTime.now(),
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: StreamBuilder<QuerySnapshot>(
        stream: _firestore.collection('funds').snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          
          var funds = snapshot.data!.docs;
          
          return SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text("MY FUNDS", style: TextStyle(color: Colors.white38, fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1.5)),
                const SizedBox(height: 15),
                // Grid of Fund Cards
                GridView.count(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisCount: 2,
                  mainAxisSpacing: 15,
                  crossAxisSpacing: 15,
                  childAspectRatio: 1.1,
                  children: [
                    _buildFundCard("Emergency Fund", funds, Colors.orangeAccent, Icons.emergency),
                    _buildFundCard("Savings", funds, Colors.greenAccent, Icons.savings),
                    _buildFundCard("Medical Fund", funds, Colors.redAccent, Icons.medical_services),
                  ],
                ),
                const SizedBox(height: 30),
                const Text("RECENT FUND ACTIVITY", style: TextStyle(color: Colors.white38, fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1.5)),
                const SizedBox(height: 15),
                _buildTransactionHistory(),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildFundCard(String name, List<QueryDocumentSnapshot> docs, Color color, IconData icon) {
    double balance = 0;
    try {
      var doc = docs.firstWhere((d) => d.id == name);
      balance = (doc['balance'] as num).toDouble();
    } catch (_) {}

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: color.withOpacity(0.05),
        borderRadius: BorderRadius.circular(25),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Icon(icon, color: color, size: 24),
              Row(
                children: [
                  InkWell(onTap: () => _showTransactionDialog(name, true), child: Icon(Icons.add_circle_outline, color: color, size: 20)),
                  const SizedBox(width: 8),
                  InkWell(onTap: () => _showTransactionDialog(name, false), child: const Icon(Icons.remove_circle_outline, color: Colors.white24, size: 20)),
                ],
              )
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name.toUpperCase(), style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.bold)),
              const SizedBox(height: 5),
              FittedBox(child: Text("LKR ${balance.toStringAsFixed(0)}", style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold))),
            ],
          )
        ],
      ),
    );
  }

  Widget _buildTransactionHistory() {
    return StreamBuilder<QuerySnapshot>(
      stream: _firestore.collection('fund_transactions').orderBy('date', descending: true).limit(10).snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const SizedBox();
        var docs = snapshot.data!.docs;
        return ListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: docs.length,
          itemBuilder: (context, index) {
            var data = docs[index];
            bool isAdd = (data['amount'] as num) > 0;
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: Colors.white.withOpacity(0.03), borderRadius: BorderRadius.circular(15)),
              child: Row(
                children: [
                  Icon(isAdd ? Icons.arrow_upward : Icons.arrow_downward, color: isAdd ? Colors.greenAccent : Colors.redAccent, size: 16),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(data['fundName'], style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
                        Text(data['note'] ?? '', style: const TextStyle(color: Colors.white24, fontSize: 10)),
                      ],
                    ),
                  ),
                  Text(
                    "${isAdd ? '+' : ''}LKR ${data['amount'].abs().toStringAsFixed(0)}",
                    style: TextStyle(color: isAdd ? Colors.greenAccent : Colors.redAccent, fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}