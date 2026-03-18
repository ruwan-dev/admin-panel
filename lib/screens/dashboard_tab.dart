import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:intl/intl.dart';
import 'package:fl_chart/fl_chart.dart';

class DashboardTab extends StatefulWidget {
  const DashboardTab({super.key});

  @override
  State<DashboardTab> createState() => _DashboardTabState();
}

class _DashboardTabState extends State<DashboardTab> {
  late FirebaseFirestore _firestore;
  final DateTime _currentMonth = DateTime.now();

  // Targets
  double _threewheelTarget = 25000;
  double _cakeTarget = 30000;
  
  // Budget Limits
  double _budgetLimit = 0;
  double _cashLimit = 0;
  double _ccLimit = 0;

  // Current Month Data
  double _threewheelIncome = 0;
  double _cakeIncome = 0;
  
  // Expenses Data
  double _budgetSpent = 0;
  double _cashSpent = 0;
  double _ccSpent = 0;

  // All Time Data
  double _totalInvestments = 0;
  double _totalReturns = 0;

  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _initializeFirestore();
    _loadDashboardData();
  }

  void _initializeFirestore() {
    try {
      _firestore = FirebaseFirestore.instanceFor(app: Firebase.app('FinanceProject'));
    } catch (e) {
      debugPrint("Firebase FinanceProject error: $e");
    }
  }

  Future<void> _loadDashboardData() async {
    setState(() => _isLoading = true);
    
    // Load Configs
    var threewheelConfig = await _firestore.collection('metadata').doc('threewheel_config').get();
    var cakeConfig = await _firestore.collection('metadata').doc('cake_config').get();
    var budgetConfig = await _firestore.collection('metadata').doc('config').get();

    if (threewheelConfig.exists) _threewheelTarget = (threewheelConfig.data()?['monthlyTarget'] ?? 25000).toDouble();
    if (cakeConfig.exists) _cakeTarget = (cakeConfig.data()?['monthlyTarget'] ?? 30000).toDouble();
    if (budgetConfig.exists) {
      _cashLimit = (budgetConfig.data()?['cashLimit'] ?? 0).toDouble();
      _ccLimit = (budgetConfig.data()?['ccLimit'] ?? 0).toDouble();
      _budgetLimit = _cashLimit + _ccLimit;
    }

    // Load Data
    final firstDay = DateTime(_currentMonth.year, _currentMonth.month, 1);
    final lastDay = DateTime(_currentMonth.year, _currentMonth.month + 1, 0);

    // Three Wheel Income (Current Month)
    var twDocs = await _firestore.collection('threewheel_income')
        .where('date', isGreaterThanOrEqualTo: firstDay)
        .where('date', isLessThanOrEqualTo: lastDay)
        .get();
    _threewheelIncome = twDocs.docs.fold(0, (sum, doc) => sum + (doc['amount'] as num).toDouble());

    // Cake Income (Current Month)
    var cakeDocs = await _firestore.collection('cake_income')
        .where('date', isGreaterThanOrEqualTo: firstDay)
        .where('date', isLessThanOrEqualTo: lastDay)
        .get();
    _cakeIncome = cakeDocs.docs.fold(0, (sum, doc) => sum + (doc['amount'] as num).toDouble());

    // Budget Spent (Current Month)
    var expenseDocs = await _firestore.collection('expenses')
        .where('date', isGreaterThanOrEqualTo: firstDay)
        .where('date', isLessThanOrEqualTo: lastDay)
        .get();
        
    _budgetSpent = 0;
    _cashSpent = 0;
    _ccSpent = 0;
    for (var doc in expenseDocs.docs) {
      double amt = (doc['amount'] as num).toDouble();
      _budgetSpent += amt;
      if (doc['method'] == 'Cash') _cashSpent += amt;
      if (doc['method'] == 'Credit Card') _ccSpent += amt;
    }

    // Investments (All Time)
    var invDocs = await _firestore.collection('investments').get();
    _totalInvestments = invDocs.docs.fold(0, (sum, doc) => sum + (doc['amount'] as num).toDouble());

    // Returns (All Time)
    var retDocs = await _firestore.collection('investment_returns').get();
    _totalReturns = retDocs.docs.fold(0, (sum, doc) => sum + (doc['amount'] as num).toDouble());

    if (mounted) setState(() => _isLoading = false);
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator(color: Color(0xFF38BDF8)));
    }

    double totalMonthlyTarget = _threewheelTarget + _cakeTarget;
    double totalMonthlyIncome = _threewheelIncome + _cakeIncome;
    double remainingToTarget = totalMonthlyTarget - totalMonthlyIncome;
    if (remainingToTarget < 0) remainingToTarget = 0;

    double progressPercent = totalMonthlyTarget > 0 ? (totalMonthlyIncome / totalMonthlyTarget).clamp(0.0, 1.0) : 0.0;

    // --- Dynamic Budget Message Logic ---
    String budgetMessage = "";
    Color messageColor = Colors.greenAccent;
    IconData messageIcon = Icons.check_circle;

    double budgetProgress = _budgetLimit > 0 ? _budgetSpent / _budgetLimit : 0;
    
    if (budgetProgress >= 1.0) {
      budgetMessage = "🚨 Budget Exceeded! You have crossed your monthly limit. Please control your Cash & CC usage immediately!";
      messageColor = Colors.redAccent;
      messageIcon = Icons.warning_rounded;
    } else if (budgetProgress >= 0.8) {
      budgetMessage = "⚠️ Careful! You have used over 80% of your budget. Keep a close eye on your Cash & CC expenses for the rest of the month.";
      messageColor = Colors.orangeAccent;
      messageIcon = Icons.error_outline_rounded;
    } else {
      budgetMessage = "✅ Great job! Your expenses are well within the budget. Keep controlling your Cash & CC usage nicely.";
      messageColor = Colors.greenAccent;
      messageIcon = Icons.check_circle_outline_rounded;
    }

    return RefreshIndicator(
      onRefresh: _loadDashboardData,
      color: const Color(0xFF38BDF8),
      backgroundColor: const Color(0xFF0F172A),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // --- Greeting & Motivation ---
            Row(
              children: [
                const CircleAvatar(
                  backgroundColor: Color(0xFF38BDF8),
                  radius: 25,
                  child: Icon(Icons.person, color: Colors.white, size: 30),
                ),
                const SizedBox(width: 15),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text("Welcome back, Ruwan! 🚀", style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 5),
                      Text(
                        progressPercent >= 1.0 
                            ? "Amazing! You crushed your income targets this month! 🏆" 
                            : "Keep pushing! LKR ${remainingToTarget.toStringAsFixed(0)} more to hit your goal.",
                        style: TextStyle(color: progressPercent >= 1.0 ? Colors.greenAccent : Colors.white54, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 30),

            // --- Overall Progress Ring ---
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.03),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.white10),
              ),
              child: Row(
                children: [
                  SizedBox(
                    height: 100,
                    width: 100,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        CircularProgressIndicator(
                          value: progressPercent,
                          strokeWidth: 10,
                          backgroundColor: Colors.white10,
                          color: const Color(0xFF38BDF8),
                          strokeCap: StrokeCap.round,
                        ),
                        Center(
                          child: Text(
                            "${(progressPercent * 100).toStringAsFixed(0)}%",
                            style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 25),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text("MONTHLY INCOME GOAL", style: TextStyle(color: Colors.white54, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1)),
                        const SizedBox(height: 5),
                        Text("LKR ${totalMonthlyTarget.toStringAsFixed(0)}", style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 10),
                        Text("Earned: LKR ${totalMonthlyIncome.toStringAsFixed(0)}", style: const TextStyle(color: Colors.greenAccent, fontSize: 12, fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 30),
            
            // --- Monthly Budget Overview (NEW) ---
            const Text("MONTHLY BUDGET & EXPENSES", style: TextStyle(color: Colors.white54, fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1.5)),
            const SizedBox(height: 15),
            
            // Dynamic Warning Message
            Container(
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                color: messageColor.withOpacity(0.1), 
                borderRadius: BorderRadius.circular(15), 
                border: Border.all(color: messageColor.withOpacity(0.3))
              ),
              child: Row(
                children: [
                  Icon(messageIcon, color: messageColor, size: 28),
                  const SizedBox(width: 15),
                  Expanded(child: Text(budgetMessage, style: TextStyle(color: messageColor, fontSize: 13, height: 1.4))),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Budget Summary Cards
            SizedBox(
              height: 120,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  _buildSummaryCard("TOTAL SPENT", _budgetSpent, _budgetLimit, Colors.redAccent), // Red
                  _buildSummaryCard("CASH", _cashSpent, _cashLimit, Colors.greenAccent), // Green
                  _buildSummaryCard("CREDIT CARD (CC)", _ccSpent, _ccLimit, Colors.blueAccent), // Blue
                ],
              ),
            ),

            const SizedBox(height: 30),
            const Text("INCOME DISTRIBUTION", style: TextStyle(color: Colors.white54, fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1.5)),
            const SizedBox(height: 15),

            // --- Pie Chart ---
            Container(
              height: 200,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.03),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.white10),
              ),
              child: totalMonthlyIncome == 0 
                ? const Center(child: Text("No income recorded yet.", style: TextStyle(color: Colors.white54)))
                : Row(
                  children: [
                    Expanded(
                      child: PieChart(
                        PieChartData(
                          sectionsSpace: 2,
                          centerSpaceRadius: 30,
                          sections: [
                            if (_threewheelIncome > 0)
                              PieChartSectionData(color: Colors.greenAccent, value: _threewheelIncome, title: '', radius: 30),
                            if (_cakeIncome > 0)
                              PieChartSectionData(color: Colors.pinkAccent, value: _cakeIncome, title: '', radius: 30),
                          ],
                        ),
                      ),
                    ),
                    Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildLegend(Colors.greenAccent, "Three-Wheel", _threewheelIncome),
                        const SizedBox(height: 15),
                        _buildLegend(Colors.pinkAccent, "Cake Biz", _cakeIncome),
                      ],
                    )
                  ],
                ),
            ),

            const SizedBox(height: 30),
            const Text("PROJECT TARGETS", style: TextStyle(color: Colors.white54, fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1.5)),
            const SizedBox(height: 15),

            // --- Individual Targets ---
            _buildTargetBar("Three-Wheel Income", _threewheelIncome, _threewheelTarget, Colors.greenAccent, Icons.local_taxi),
            const SizedBox(height: 15),
            _buildTargetBar("Cake Business Income", _cakeIncome, _cakeTarget, Colors.pinkAccent, Icons.cake),

            const SizedBox(height: 30),
            const Text("INVESTMENT OVERVIEW", style: TextStyle(color: Colors.white54, fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1.5)),
            const SizedBox(height: 15),

            // --- Investment ROI Card ---
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: [Colors.blueAccent.withOpacity(0.2), Colors.purpleAccent.withOpacity(0.2)]),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.blueAccent.withOpacity(0.3)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text("TOTAL INVESTED", style: TextStyle(color: Colors.white54, fontSize: 10, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 5),
                        Text("LKR ${_totalInvestments.toStringAsFixed(0)}", style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ),
                  Container(width: 1, height: 40, color: Colors.white24),
                  const SizedBox(width: 15),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text("TOTAL RETURNS", style: TextStyle(color: Colors.white54, fontSize: 10, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 5),
                        Text("LKR ${_totalReturns.toStringAsFixed(0)}", style: const TextStyle(color: Colors.greenAccent, fontSize: 16, fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryCard(String label, double spent, double allocation, Color color) {
    double progress = (allocation > 0) ? (spent / allocation).clamp(0.0, 1.0) : 0.0;
    return Container(
      width: 180, margin: const EdgeInsets.only(right: 12),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(color: color.withOpacity(0.05), borderRadius: BorderRadius.circular(20), border: Border.all(color: color.withOpacity(0.2))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(label, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          FittedBox(
            child: Text(
              allocation > 0 
                ? "LKR ${spent.toStringAsFixed(0)} / LKR ${allocation.toStringAsFixed(0)}" 
                : "LKR ${spent.toStringAsFixed(0)}", 
              style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold)
            )
          ),
          if (allocation > 0) ...[
            const SizedBox(height: 10),
            LinearProgressIndicator(value: progress, backgroundColor: Colors.white10, color: (spent > allocation ? Colors.redAccent : color), minHeight: 4, borderRadius: BorderRadius.circular(10)),
          ]
        ],
      ),
    );
  }

  Widget _buildLegend(Color color, String text, double amount) {
    return Row(
      children: [
        Container(width: 12, height: 12, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 8),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(text, style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.bold)),
            Text("LKR ${amount.toStringAsFixed(0)}", style: const TextStyle(color: Colors.white, fontSize: 11)),
          ],
        )
      ],
    );
  }

  Widget _buildTargetBar(String title, double current, double target, Color color, IconData icon, {bool isExpense = false}) {
    double progress = target > 0 ? (current / target).clamp(0.0, 1.0) : 0.0;
    Color barColor = isExpense && progress >= 1.0 ? Colors.redAccent : color; 

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: Colors.white.withOpacity(0.03), borderRadius: BorderRadius.circular(20), border: Border.all(color: Colors.white10)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(icon, color: barColor, size: 18),
                  const SizedBox(width: 10),
                  Text(title, style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold)),
                ],
              ),
              Text("${(progress * 100).toStringAsFixed(0)}%", style: TextStyle(color: barColor, fontWeight: FontWeight.bold)),
            ],
          ),
          const SizedBox(height: 15),
          LinearProgressIndicator(
            value: progress,
            backgroundColor: Colors.white10,
            color: barColor,
            minHeight: 8,
            borderRadius: BorderRadius.circular(10),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text("Current: LKR ${current.toStringAsFixed(0)}", style: const TextStyle(color: Colors.white54, fontSize: 11)),
              Text(target > 0 ? "Target: LKR ${target.toStringAsFixed(0)}" : "No Target Set", style: const TextStyle(color: Colors.white54, fontSize: 11)),
            ],
          ),
        ],
      ),
    );
  }
}