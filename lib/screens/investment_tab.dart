import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:intl/intl.dart';
import 'package:flutter/services.dart';

class InvestmentTab extends StatefulWidget {
  const InvestmentTab({super.key});

  @override
  State<InvestmentTab> createState() => _InvestmentTabState();
}

class _InvestmentTabState extends State<InvestmentTab> {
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

  void _showAddInvestmentDialog() {
    final nameCtrl = TextEditingController();
    final amountCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1E293B),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text("Add New Investment", style: TextStyle(color: Colors.white)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildTextField(nameCtrl, "e.g. Google Play Console", label: "INVESTMENT NAME"),
            const SizedBox(height: 15),
            _buildTextField(amountCtrl, "Amount", isNumber: true, label: "AMOUNT (LKR)"),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancel", style: TextStyle(color: Colors.white54))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.blueAccent),
            onPressed: () async {
              if (nameCtrl.text.isNotEmpty && amountCtrl.text.isNotEmpty) {
                await _firestore.collection('investments').add({
                  'name': nameCtrl.text,
                  'amount': double.parse(amountCtrl.text),
                  'date': DateTime.now(),
                });
                if (mounted) Navigator.pop(context);
              }
            },
            child: const Text("Add", style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _showAddReturnDialog() {
    final nameCtrl = TextEditingController();
    final amountCtrl = TextEditingController();
    DateTime selectedDate = DateTime.now();

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) {
          return AlertDialog(
            backgroundColor: const Color(0xFF1E293B),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: const Text("Add Investment Return", style: TextStyle(color: Colors.white)),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                InkWell(
                  onTap: () async {
                    DateTime? picked = await showDatePicker(
                      context: context,
                      initialDate: selectedDate,
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2101),
                    );
                    if (picked != null) {
                      setModalState(() => selectedDate = picked);
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 12),
                    decoration: BoxDecoration(color: Colors.white.withOpacity(0.05), borderRadius: BorderRadius.circular(12)),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(DateFormat('yyyy-MM-dd').format(selectedDate), style: const TextStyle(color: Colors.white)),
                        const Icon(Icons.calendar_today, color: Color(0xFF38BDF8), size: 18),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 15),
                _buildTextField(nameCtrl, "e.g. App Sales, Dividends", label: "RETURN SOURCE"),
                const SizedBox(height: 15),
                _buildTextField(amountCtrl, "Amount", isNumber: true, label: "AMOUNT (LKR)"),
              ],
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancel", style: TextStyle(color: Colors.white54))),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
                onPressed: () async {
                  if (nameCtrl.text.isNotEmpty && amountCtrl.text.isNotEmpty) {
                    await _firestore.collection('investment_returns').add({
                      'name': nameCtrl.text,
                      'amount': double.parse(amountCtrl.text),
                      'date': selectedDate,
                    });
                    if (mounted) Navigator.pop(context);
                  }
                },
                child: const Text("Add", style: TextStyle(color: Colors.white)),
              ),
            ],
          );
        }
      ),
    );
  }

  void _deleteRecord(String collection, String docId) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF0F172A),
        title: const Text("Delete Record?", style: TextStyle(color: Colors.white)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancel")),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () async {
              await _firestore.collection(collection).doc(docId).delete();
              if (mounted) Navigator.pop(context);
            },
            child: const Text("Delete", style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: StreamBuilder<QuerySnapshot>(
          stream: _firestore.collection('investments').orderBy('date', descending: true).snapshots(),
          builder: (context, invSnapshot) {
            return StreamBuilder<QuerySnapshot>(
              stream: _firestore.collection('investment_returns').orderBy('date', descending: true).snapshots(),
              builder: (context, retSnapshot) {
                
                if (invSnapshot.hasError || retSnapshot.hasError) {
                  return const Center(child: Text("Error loading data", style: TextStyle(color: Colors.redAccent)));
                }

                List<QueryDocumentSnapshot> investments = invSnapshot.data?.docs ?? [];
                List<QueryDocumentSnapshot> returns = retSnapshot.data?.docs ?? [];

                double totalInvested = 0;
                for (var doc in investments) {
                  totalInvested += (doc['amount'] as num).toDouble();
                }

                double totalReturns = 0;
                for (var doc in returns) {
                  totalReturns += (doc['amount'] as num).toDouble();
                }

                double netProfit = totalReturns - totalInvested;

                return Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.only(top: 15, left: 20, right: 10, bottom: 10),
                      alignment: Alignment.centerLeft,
                      child: const Text("MY INVESTMENTS & ROI", style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold, letterSpacing: 1)),
                    ),

                    _buildSummaryTable(totalInvested, totalReturns, netProfit),

                    const SizedBox(height: 20),

                    const TabBar(
                      indicatorColor: Color(0xFF38BDF8),
                      labelColor: Color(0xFF38BDF8),
                      unselectedLabelColor: Colors.white54,
                      tabs: [
                        Tab(text: "Returns (Income)", icon: Icon(Icons.payments)),
                        Tab(text: "Invested Capital", icon: Icon(Icons.account_balance)),
                      ],
                    ),

                    Expanded(
                      child: TabBarView(
                        children: [
                          _buildReturnsView(returns),
                          _buildInvestmentsView(investments),
                        ],
                      ),
                    ),
                  ],
                );
              }
            );
          }
        ),
      ),
    );
  }

  Widget _buildSummaryTable(double invested, double returns, double netProfit) {
    bool isProfit = netProfit >= 0;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.03),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(child: _buildTableCell("TOTAL INVESTED", invested, Colors.blueAccent)),
              Container(width: 1, height: 60, color: Colors.white10),
              Expanded(child: _buildTableCell("TOTAL RETURNS", returns, Colors.greenAccent)),
            ],
          ),
          const Divider(color: Colors.white10, height: 1),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 15),
            decoration: BoxDecoration(
              color: isProfit ? Colors.green.withOpacity(0.1) : Colors.orangeAccent.withOpacity(0.1),
              borderRadius: const BorderRadius.vertical(bottom: Radius.circular(15)),
            ),
            child: Column(
              children: [
                Text(isProfit ? "NET PROFIT" : "NET LOSS", style: TextStyle(color: isProfit ? Colors.green : Colors.orangeAccent, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1)),
                const SizedBox(height: 5),
                Text("LKR ${netProfit.abs().toStringAsFixed(0)}", style: TextStyle(color: isProfit ? Colors.green : Colors.orangeAccent, fontSize: 20, fontWeight: FontWeight.bold)),
              ],
            ),
          )
        ],
      ),
    );
  }

  Widget _buildTableCell(String title, double amount, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(title, style: TextStyle(color: color, fontSize: 9, fontWeight: FontWeight.bold, letterSpacing: 0.5), textAlign: TextAlign.center),
          const SizedBox(height: 5),
          FittedBox(child: Text("LKR ${amount.toStringAsFixed(0)}", style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold))),
        ],
      ),
    );
  }

  Widget _buildReturnsView(List<QueryDocumentSnapshot> returns) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(15),
          child: ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green.withOpacity(0.2),
              foregroundColor: Colors.green,
              minimumSize: const Size(double.infinity, 50),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
            ),
            onPressed: _showAddReturnDialog,
            icon: const Icon(Icons.add),
            label: const Text("ADD RETURN (INCOME)", style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ),
        Expanded(
          child: returns.isEmpty
              ? const Center(child: Text("No returns recorded yet.", style: TextStyle(color: Colors.white54)))
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 15),
                  itemCount: returns.length,
                  itemBuilder: (ctx, idx) {
                    var data = returns[idx];
                    DateTime date = (data['date'] as Timestamp).toDate();
                    return GestureDetector(
                      onLongPress: () => _deleteRecord('investment_returns', data.id),
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(15),
                        decoration: BoxDecoration(color: Colors.white.withOpacity(0.05), borderRadius: BorderRadius.circular(15)),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(color: Colors.greenAccent.withOpacity(0.2), borderRadius: BorderRadius.circular(10)),
                                    child: const Icon(Icons.trending_up, color: Colors.greenAccent, size: 20),
                                  ),
                                  const SizedBox(width: 15),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(data['name'], style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                                        const SizedBox(height: 3),
                                        Text(DateFormat('MMM dd, yyyy').format(date), style: const TextStyle(color: Colors.white38, fontSize: 12)),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text("+ LKR ${data['amount']}", style: const TextStyle(color: Colors.greenAccent, fontWeight: FontWeight.bold, fontSize: 16)),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildInvestmentsView(List<QueryDocumentSnapshot> investments) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(15),
          child: ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.blueAccent.withOpacity(0.2),
              foregroundColor: Colors.blueAccent,
              minimumSize: const Size(double.infinity, 50),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
            ),
            onPressed: _showAddInvestmentDialog,
            icon: const Icon(Icons.add),
            label: const Text("ADD NEW INVESTMENT", style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ),
        Expanded(
          child: investments.isEmpty
              ? const Center(child: Text("No investments recorded.", style: TextStyle(color: Colors.white54)))
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 15),
                  itemCount: investments.length,
                  itemBuilder: (ctx, idx) {
                    var data = investments[idx];
                    DateTime date = (data['date'] as Timestamp).toDate();
                    return GestureDetector(
                      onLongPress: () => _deleteRecord('investments', data.id),
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(15),
                        decoration: BoxDecoration(color: Colors.white.withOpacity(0.05), borderRadius: BorderRadius.circular(15)),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(color: Colors.blueAccent.withOpacity(0.2), borderRadius: BorderRadius.circular(10)),
                                    child: const Icon(Icons.account_balance, color: Colors.blueAccent, size: 20),
                                  ),
                                  const SizedBox(width: 15),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(data['name'], style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                                        const SizedBox(height: 3),
                                        Text(DateFormat('MMM dd, yyyy').format(date), style: const TextStyle(color: Colors.white38, fontSize: 12)),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text("- LKR ${data['amount']}", style: const TextStyle(color: Colors.blueAccent, fontWeight: FontWeight.bold, fontSize: 16)),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildTextField(TextEditingController controller, String hint, {bool isNumber = false, String? label}) {
    return TextField(
      controller: controller,
      keyboardType: isNumber ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text,
      inputFormatters: isNumber ? [FilteringTextInputFormatter.allow(RegExp(r'^\d+\.?\d*'))] : [],
      style: const TextStyle(color: Colors.white, fontSize: 14),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: Color(0xFF38BDF8), fontSize: 12),
        hintText: hint,
        hintStyle: const TextStyle(color: Colors.white24),
        filled: true,
        fillColor: Colors.white.withOpacity(0.05),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
        contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 15),
      ),
    );
  }
}