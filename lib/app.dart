import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'theme/app_theme.dart';
import 'providers/user_provider.dart';
import 'providers/mood_provider.dart';
import 'providers/medication_provider.dart';
import 'providers/sleep_provider.dart';
import 'providers/record_providers.dart';
import 'screens/splash/splash_screen.dart';

class YangfanApp extends StatelessWidget {
  const YangfanApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => UserProvider()..init()),
        ChangeNotifierProvider(create: (_) => MoodProvider()),
        ChangeNotifierProvider(create: (_) => MedicationProvider()),
        ChangeNotifierProvider(create: (_) => SleepProvider()),
        ChangeNotifierProvider(create: (_) => DiaryProvider()),
        ChangeNotifierProvider(create: (_) => AppointmentProvider()),
        ChangeNotifierProvider(create: (_) => UpcomingAppointmentProvider()),
        ChangeNotifierProvider(create: (_) => ExerciseProvider()),
        ChangeNotifierProvider(create: (_) => DreamProvider()),
        ChangeNotifierProvider(create: (_) => CognitionProvider()),
        ChangeNotifierProvider(create: (_) => HallucinationProvider()),
        ChangeNotifierProvider(create: (_) => CompulsiveBehaviorProvider()),
        ChangeNotifierProvider(create: (_) => ObsessiveThoughtProvider()),
        ChangeNotifierProvider(create: (_) => EmotionEventProvider()),
        ChangeNotifierProvider(create: (_) => SocialActivityProvider()),
        ChangeNotifierProvider(create: (_) => OutdoorActivityProvider()),
        ChangeNotifierProvider(create: (_) => FocusProvider()),
        ChangeNotifierProvider(create: (_) => ManiaProvider()),
      ],
      child: MaterialApp(
        title: '扬帆健康',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        themeMode: ThemeMode.light,
        home: const SplashScreen(),
      ),
    );
  }
}
