import 'package:firebase_core/firebase_core.dart';
import 'core/constants.dart';
import 'firebase_options.dart';

Future<void> initFirebase() async {
  if (useDummyData) return;
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
}