import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:provider/provider.dart';
import 'package:flutter/foundation.dart';
import 'firebase_options.dart';
import 'theme/app_theme.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'providers/quiz_provider.dart';
import 'utils/gemini_loader.dart';

void main() async {
  // Flutter Engine එක initialize කිරීම
  WidgetsFlutterBinding.ensureInitialized();

  try {
    // 1. ප්‍රධාන GK App එක (Default App) Initialize කිරීම
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    debugPrint("✅ Default Firebase App Initialized");

    // 2. පෞද්ගලික Finance App එක (Secondary App) Initialize කිරීම
    // මම මෙතන check එකක් දැම්මා දැනටමත් initialize වෙලාද කියලා බලන්න (Errors වැළැක්වීමට)
    try {
      Firebase.app('FinanceProject');
      debugPrint("ℹ️ Finance Project already initialized");
    } catch (e) {
      await Firebase.initializeApp(
        name: 'FinanceProject',
        options: const FirebaseOptions(
          apiKey: "AIzaSyCuBoHNIg4CSPOzmMTZE3dGz-u19qj9P-g",
          appId: "1:1004801540544:android:a311850f6df416b02e0825",
          messagingSenderId: "1004801540544",
          projectId: "my-financial-a528e",
          storageBucket: "my-financial-a528e.firebasestorage.app",
          authDomain: "my-financial-a528e.firebaseapp.com",
        ),
      );
      debugPrint("✅ Finance Project Initialized Successfully");
    }

    if (kIsWeb) {
      await FirebaseAuth.instance.setPersistence(Persistence.LOCAL);
    }
  } catch (e) {
    debugPrint("❌ Firebase initialization error: $e");
  }

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => QuizProvider()),
      ],
      child: MaterialApp(
        title: 'AstroQuiz & Finance',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.darkTheme,
        home: const AuthWrapper(),
      ),
    );
  }
}

// Background gradient එක පෙන්වන Wrapper එක
class MainBackgroundWrapper extends StatelessWidget {
  final Widget child;
  const MainBackgroundWrapper({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppTheme.color1,
            AppTheme.color2,
            AppTheme.color3,
          ],
          stops: [0.0, 0.5, 1.0],
        ),
      ),
      child: child,
    );
  }
}

// Auth status එක බලලා අදාළ screen එක පෙන්වන Wrapper එක
class AuthWrapper extends StatelessWidget {
  const AuthWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const MainBackgroundWrapper(
            child: Scaffold(
              backgroundColor: Colors.transparent,
              body: Center(
                child: GeminiLoader(size: 80),
              ),
            ),
          );
        }
        
        if (snapshot.hasData && snapshot.data != null) {
          return const MainBackgroundWrapper(child: HomeScreen());
        }
        
        return const MainBackgroundWrapper(child: LoginScreen());
      },
    );
  }
}