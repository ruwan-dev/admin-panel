import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'dart:math' as math;
import 'admin_panel.dart';
import 'login_screen.dart';
import 'budget_tab.dart'; 
import 'three_wheel_tab.dart'; 
import 'investment_tab.dart'; 
import 'cake_business_tab.dart'; 
import 'dashboard_tab.dart'; 
import 'funds_tab.dart'; // අලුතින් හදපු Funds Tab එක Import කළා
import '../main.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String _currentLabel = "Home";

  Widget _getScreen(bool isAdmin) {
    switch (_currentLabel) {
      case "Home": 
        return const DashboardTab();
      case "Budget": 
        return const BudgetTab();
      case "Funds": // Funds Tab එකට අදාළ Case එක
        return const FundsTab();
      case "ThreeWheel": 
        return const ThreeWheelTab();
      case "Investments": 
        return const InvestmentTab();
      case "Cake Biz": 
        return const CakeBusinessTab();
      case "AstroQuiz Admin": 
        return isAdmin ? const AdminPanel() : const DashboardTab();
      default: 
        return const DashboardTab();
    }
  }

  void _onItemTapped(String label) {
    if (label == "Logout") { 
      _showLogoutDialog(); 
      return; 
    }
    setState(() { _currentLabel = label; });
  }

  void _showLogoutDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF0F172A),
        title: const Text("Logout", style: TextStyle(color: Colors.white)),
        content: const Text("Are you sure?", style: TextStyle(color: Colors.white70)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancel")),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () async {
              await FirebaseAuth.instance.signOut();
              if (mounted) Navigator.pushReplacement(context, MaterialPageRoute(builder: (context) => const MainBackgroundWrapper(child: LoginScreen())));
            },
            child: const Text("Logout"),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final User? currentUser = FirebaseAuth.instance.currentUser;
    final bool isAdmin = currentUser?.email == "admin@gmail.com";

    // Navigation Items list එක update කළා
    List<BottomNavigationBarItem> navItems = [
      const BottomNavigationBarItem(icon: Icon(Icons.dashboard_rounded), label: "Home"),
      const BottomNavigationBarItem(icon: Icon(Icons.account_balance_wallet_rounded), label: "Budget"),
      const BottomNavigationBarItem(icon: Icon(Icons.savings_rounded), label: "Funds"), // අලුත් Funds Item එක
      const BottomNavigationBarItem(icon: Icon(Icons.local_taxi_rounded), label: "ThreeWheel"),
      const BottomNavigationBarItem(icon: Icon(Icons.cake_rounded), label: "Cake Biz"),
      const BottomNavigationBarItem(icon: Icon(Icons.trending_up_rounded), label: "Investments"),
    ];
    
    if (isAdmin) {
      navItems.add(const BottomNavigationBarItem(icon: Icon(Icons.rocket_launch), label: "AstroQuiz Admin"));
    }
    navItems.add(const BottomNavigationBarItem(icon: Icon(Icons.logout, color: Colors.redAccent), label: "Logout"));

    int currentIndex = navItems.indexWhere((item) => item.label == _currentLabel);
    if (currentIndex == -1) currentIndex = 0;

    return Scaffold(
      backgroundColor: Colors.transparent, 
      body: SafeArea(child: _getScreen(isAdmin)),
      bottomNavigationBar: BottomNavigationBar(
        backgroundColor: const Color(0xFF0F172A).withOpacity(0.9),
        type: BottomNavigationBarType.fixed, 
        selectedItemColor: const Color(0xFF38BDF8),
        unselectedItemColor: Colors.white24,
        selectedFontSize: 9, // අයිතම වැඩි නිසා font size එක චුට්ටක් අඩු කළා
        unselectedFontSize: 9,
        currentIndex: currentIndex,
        onTap: (index) => _onItemTapped(navItems[index].label ?? ""),
        items: navItems,
      ),
    );
  }
}