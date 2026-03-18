import 'dart:io';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:intl/intl.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:screenshot/screenshot.dart';
import '../theme/app_theme.dart';

class ThreeWheelTab extends StatefulWidget {
  const ThreeWheelTab({super.key});

  @override
  State<ThreeWheelTab> createState() => _ThreeWheelTabState();
}

class _ThreeWheelTabState extends State<ThreeWheelTab> {
  late FirebaseFirestore _firestore;
  final ScreenshotController _screenshotController = ScreenshotController();
  final DateTime _currentMonth = DateTime.now();

  double _monthlyTarget = 25000; 

  @override
  void initState() {
    super.initState();
    _initializeFirestore();
    _loadConfig();
  }

  void _initializeFirestore() {
    try {
      _firestore = FirebaseFirestore.instanceFor(app: Firebase.app('FinanceProject'));
    } catch (e) {
      debugPrint("Firebase FinanceProject error: $e");
    }
  }

  Future<void> _loadConfig() async {
    var doc = await _firestore.collection('metadata').doc('threewheel_config').get();
    if (doc.exists) {
      setState(() {
        _monthlyTarget = (doc.data()?['monthlyTarget'] ?? 25000).toDouble();
      });
    }
  }

  Future<void> _saveConfig(double target) async {
    await _firestore.collection('metadata').doc('threewheel_config').set({
      'monthlyTarget': target,
    });
    setState(() {
      _monthlyTarget = target;
    });
  }

  void _showConfigDialog() {
    final targetCtrl = TextEditingController(text: _monthlyTarget.toString());

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1E293B),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text("Three-Wheel Config", style: TextStyle(color: Colors.white)),
        content: _buildTextField(targetCtrl, "Monthly Income Target", isNumber: true, label: "TARGET INCOME"),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancel", style: TextStyle(color: Colors.white54))),
          ElevatedButton(
            onPressed: () {
              _saveConfig(double.tryParse(targetCtrl.text) ?? 0);
              Navigator.pop(context);
            },
            child: const Text("Save"),
          ),
        ],
      ),
    );
  }

  void _showAddIncomeDialog() {
    final amountCtrl = TextEditingController();
    DateTime selectedDate = DateTime.now();

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) {
          return AlertDialog(
            backgroundColor: const Color(0xFF1E293B),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: const Text("Add Daily Income", style: TextStyle(color: Colors.white)),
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
                _buildTextField(amountCtrl, "Income Amount", isNumber: true, label: "AMOUNT (LKR)"),
              ],
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancel", style: TextStyle(color: Colors.white54))),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
                onPressed: () async {
                  if (amountCtrl.text.isNotEmpty) {
                    await _firestore.collection('threewheel_income').add({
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

  void _showAddExpenseDialog() {
    final nameCtrl = TextEditingController();
    final amountCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1E293B),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text("Add Investment / Expense", style: TextStyle(color: Colors.white)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildTextField(nameCtrl, "e.g. Tyre, Maintenance", label: "DESCRIPTION"),
            const SizedBox(height: 15),
            _buildTextField(amountCtrl, "Amount", isNumber: true, label: "AMOUNT (LKR)"),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancel", style: TextStyle(color: Colors.white54))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () async {
              if (nameCtrl.text.isNotEmpty && amountCtrl.text.isNotEmpty) {
                await _firestore.collection('threewheel_expenses').add({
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

  Future<void> _shareImageCard(List<QueryDocumentSnapshot> incomes) async {
    if (incomes.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("No income data to share")));
      return;
    }

    final Uint8List? imageBytes = await _screenshotController.captureFromWidget(_buildReportCard(incomes));
    
    if (imageBytes != null) {
      final xFile = XFile.fromData(
        imageBytes,
        mimeType: 'image/png',
        name: 'threewheel_report.png',
      );
      await Share.shareXFiles([xFile], text: 'Three-Wheel Monthly Report 🛺📊');
    }
  }

  Widget _buildReportCard(List<QueryDocumentSnapshot> incomes) {
    double totalEarned = 0;
    
    List<QueryDocumentSnapshot> sortedIncomes = List.from(incomes);
    sortedIncomes.sort((a, b) => (a['date'] as Timestamp).compareTo(b['date'] as Timestamp));

    for (var doc in sortedIncomes) {
      totalEarned += (doc['amount'] as num).toDouble();
    }

    double arrears = _monthlyTarget - totalEarned;
    bool isProfit = arrears <= 0;

    return Container(
      width: 420,
      padding: const EdgeInsets.all(30),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFF38BDF8).withOpacity(0.3), width: 2),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(color: const Color(0xFF38BDF8).withOpacity(0.2), borderRadius: BorderRadius.circular(12)),
                    child: const Icon(Icons.local_taxi_rounded, color: Color(0xFF38BDF8), size: 28),
                  ),
                  const SizedBox(width: 15),
                  const Text("THREE-WHEEL\nINCOME REPORT", style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold, letterSpacing: 1.2, height: 1.3)),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(color: Colors.white.withOpacity(0.1), borderRadius: BorderRadius.circular(20)),
                child: Text(DateFormat('MMM yyyy').format(_currentMonth).toUpperCase(), style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
          const SizedBox(height: 35),
          
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.greenAccent.withOpacity(0.1),
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: Colors.greenAccent.withOpacity(0.3)),
            ),
            child: Column(
              children: [
                const Text("TOTAL EARNED THIS MONTH", style: TextStyle(color: Colors.greenAccent, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1)),
                const SizedBox(height: 8),
                Text("LKR ${totalEarned.toStringAsFixed(0)}", style: const TextStyle(color: Colors.greenAccent, fontSize: 36, fontWeight: FontWeight.bold)),
              ],
            ),
          ),
          const SizedBox(height: 15),

          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(15),
                  decoration: BoxDecoration(color: Colors.white.withOpacity(0.05), borderRadius: BorderRadius.circular(15)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text("TARGET", style: TextStyle(color: Colors.white54, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1)),
                      const SizedBox(height: 5),
                      Text("LKR ${_monthlyTarget.toStringAsFixed(0)}", style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 15),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(15),
                  decoration: BoxDecoration(
                    color: isProfit ? Colors.green.withOpacity(0.1) : Colors.orangeAccent.withOpacity(0.1), 
                    borderRadius: BorderRadius.circular(15)
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(isProfit ? "EXTRA PROFIT" : "ARREARS (DUE)", style: TextStyle(color: isProfit ? Colors.green : Colors.orangeAccent, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1)),
                      const SizedBox(height: 5),
                      Text("LKR ${arrears.abs().toStringAsFixed(0)}", style: TextStyle(color: isProfit ? Colors.green : Colors.orangeAccent, fontSize: 18, fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 35),
          const Text("DAILY BREAKDOWN", style: TextStyle(color: Colors.white54, fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1.5)),
          const SizedBox(height: 15),

          Column(
            children: sortedIncomes.map((doc) {
              DateTime date = (doc['date'] as Timestamp).toDate();
              double amount = (doc['amount'] as num).toDouble();
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 15),
                decoration: BoxDecoration(color: Colors.white.withOpacity(0.03), borderRadius: BorderRadius.circular(12)),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.check_circle, color: Colors.greenAccent, size: 16),
                        const SizedBox(width: 12),
                        Text(DateFormat('MMM dd, yyyy').format(date), style: const TextStyle(color: Colors.white70, fontSize: 14)),
                      ],
                    ),
                    Text("LKR ${amount.toStringAsFixed(0)}", style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15)),
                  ],
                ),
              );
            }).toList(),
          ),

          const SizedBox(height: 35),
          const Divider(color: Colors.white10),
          const SizedBox(height: 15),
          
          Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.flash_on_rounded, color: Color(0xFF38BDF8), size: 14),
                const SizedBox(width: 5),
                Text("Generated by Ruwan's System", style: TextStyle(color: Colors.white.withOpacity(0.3), fontSize: 11, fontWeight: FontWeight.bold)),
              ],
            ),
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
          stream: _firestore.collection('threewheel_income').orderBy('date', descending: true).snapshots(),
          builder: (context, incomeSnapshot) {
            return StreamBuilder<QuerySnapshot>(
              stream: _firestore.collection('threewheel_expenses').orderBy('date', descending: true).snapshots(),
              builder: (context, expenseSnapshot) {
                
                if (incomeSnapshot.hasError || expenseSnapshot.hasError) {
                  return const Center(child: Text("Error loading data", style: TextStyle(color: Colors.redAccent)));
                }

                List<QueryDocumentSnapshot> incomes = incomeSnapshot.data?.docs ?? [];
                List<QueryDocumentSnapshot> expenses = expenseSnapshot.data?.docs ?? [];

                // Calculate Total Investment
                double totalInvestment = 0;
                for (var doc in expenses) {
                  totalInvestment += (doc['amount'] as num).toDouble();
                }

                // Calculate All-Time Income & Monthly Income
                double totalAllTimeIncome = 0;
                double monthIncome = 0;
                List<QueryDocumentSnapshot> currentMonthIncomes = [];
                
                for (var doc in incomes) {
                  double amt = (doc['amount'] as num).toDouble();
                  totalAllTimeIncome += amt; // Add to All-Time Total

                  DateTime date = (doc['date'] as Timestamp).toDate();
                  if (date.month == _currentMonth.month && date.year == _currentMonth.year) {
                    monthIncome += amt; // Add to Monthly Total
                    currentMonthIncomes.add(doc);
                  }
                }

                double arrears = _monthlyTarget - monthIncome;

                return Column(
                  children: [
                    // --- Top Header ---
                    Container(
                      padding: const EdgeInsets.only(top: 15, left: 20, right: 10, bottom: 10),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text("THREE WHEEL PROJECT", style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold, letterSpacing: 1)),
                          Row(
                            children: [
                              IconButton(onPressed: _showConfigDialog, icon: const Icon(Icons.settings, color: Colors.white54)),
                              IconButton(onPressed: () => _shareImageCard(currentMonthIncomes), icon: const Icon(Icons.ios_share_rounded, color: Color(0xFF38BDF8))),
                            ],
                          ),
                        ],
                      ),
                    ),

                    // --- Responsive Summary Table ---
                    _buildSummaryTable(totalAllTimeIncome, totalInvestment, _monthlyTarget, monthIncome, arrears),

                    const SizedBox(height: 20),

                    // --- Tabs ---
                    const TabBar(
                      indicatorColor: Color(0xFF38BDF8),
                      labelColor: Color(0xFF38BDF8),
                      unselectedLabelColor: Colors.white54,
                      tabs: [
                        Tab(text: "Daily Income", icon: Icon(Icons.payments)),
                        Tab(text: "Investments", icon: Icon(Icons.build_circle)),
                      ],
                    ),

                    // --- Tab Views ---
                    Expanded(
                      child: TabBarView(
                        children: [
                          _buildIncomeView(currentMonthIncomes),
                          _buildExpenseView(expenses),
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

  // --- NEW: Responsive Table UI for Summary ---
  Widget _buildSummaryTable(double allTime, double investment, double target, double monthEarned, double arrears) {
    bool isProfit = arrears <= 0;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.03),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        children: [
          // Row 1
          Row(
            children: [
              Expanded(child: _buildTableCell("ALL-TIME EARNED", allTime, Colors.amberAccent)),
              Container(width: 1, height: 60, color: Colors.white10),
              Expanded(child: _buildTableCell("TOTAL INVESTMENT", investment, Colors.redAccent)),
            ],
          ),
          const Divider(color: Colors.white10, height: 1),
          // Row 2
          Row(
            children: [
              Expanded(child: _buildTableCell("MONTHLY TARGET", target, Colors.blueAccent)),
              Container(width: 1, height: 60, color: Colors.white10),
              Expanded(child: _buildTableCell("MONTHLY EARNED", monthEarned, Colors.greenAccent)),
            ],
          ),
          const Divider(color: Colors.white10, height: 1),
          // Row 3 (Full Width Arrears/Profit)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 15),
            decoration: BoxDecoration(
              color: isProfit ? Colors.green.withOpacity(0.1) : Colors.orangeAccent.withOpacity(0.1),
              borderRadius: const BorderRadius.vertical(bottom: Radius.circular(15)),
            ),
            child: Column(
              children: [
                Text(isProfit ? "EXTRA PROFIT" : "ARREARS (DUE)", style: TextStyle(color: isProfit ? Colors.green : Colors.orangeAccent, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1)),
                const SizedBox(height: 5),
                Text("LKR ${arrears.abs().toStringAsFixed(0)}", style: TextStyle(color: isProfit ? Colors.green : Colors.orangeAccent, fontSize: 20, fontWeight: FontWeight.bold)),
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

  // --- List Views ---

  Widget _buildIncomeView(List<QueryDocumentSnapshot> incomes) {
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
            onPressed: _showAddIncomeDialog,
            icon: const Icon(Icons.add),
            label: const Text("ADD DAILY INCOME", style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ),
        Expanded(
          child: incomes.isEmpty
              ? const Center(child: Text("No income recorded for this month.", style: TextStyle(color: Colors.white54)))
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 15),
                  itemCount: incomes.length,
                  itemBuilder: (ctx, idx) {
                    var data = incomes[idx];
                    DateTime date = (data['date'] as Timestamp).toDate();
                    return GestureDetector(
                      onLongPress: () => _deleteRecord('threewheel_income', data.id),
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(15),
                        decoration: BoxDecoration(color: Colors.white.withOpacity(0.05), borderRadius: BorderRadius.circular(15)),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.calendar_today, color: Colors.greenAccent, size: 18),
                                const SizedBox(width: 15),
                                Text(DateFormat('yyyy - MMM - dd').format(date), style: const TextStyle(color: Colors.white, fontSize: 16)),
                              ],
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

  Widget _buildExpenseView(List<QueryDocumentSnapshot> expenses) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(15),
          child: ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent.withOpacity(0.2),
              foregroundColor: Colors.redAccent,
              minimumSize: const Size(double.infinity, 50),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
            ),
            onPressed: _showAddExpenseDialog,
            icon: const Icon(Icons.add),
            label: const Text("ADD EXPENSE / INVESTMENT", style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ),
        Expanded(
          child: expenses.isEmpty
              ? const Center(child: Text("No investments recorded.", style: TextStyle(color: Colors.white54)))
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 15),
                  itemCount: expenses.length,
                  itemBuilder: (ctx, idx) {
                    var data = expenses[idx];
                    DateTime date = (data['date'] as Timestamp).toDate();
                    return GestureDetector(
                      onLongPress: () => _deleteRecord('threewheel_expenses', data.id),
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
                                  const Icon(Icons.build, color: Colors.redAccent, size: 18),
                                  const SizedBox(width: 15),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(data['name'], style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                                        Text(DateFormat('yyyy-MM-dd').format(date), style: const TextStyle(color: Colors.white38, fontSize: 12)),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text("- LKR ${data['amount']}", style: const TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold, fontSize: 16)),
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