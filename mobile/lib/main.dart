import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'screens/stream_desk_home.dart';
import 'theme/deck_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await WakelockPlus.enable();
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  runApp(const StreamDeskApp());
}

class StreamDeskApp extends StatelessWidget {
  const StreamDeskApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Stream Deck',
      debugShowCheckedModeBanner: false,
      theme: DeckTheme.buildTheme(),
      home: const StreamDeskHome(),
    );
  }
}
