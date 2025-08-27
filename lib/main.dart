import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'pages/app_theme.dart';
// Importe tes pages ici
import 'pages/sign_up_page.dart';
import 'pages/parent_home_page.dart';
import 'pages/etudiant_home_page.dart';
import 'pages/sign_in_page.dart'; // N'oublie pas de créer ce fichier si ce n'est pas fait

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SharedPreferences prefs = await SharedPreferences.getInstance();

  String? userData = prefs.getString('user');

  Widget defaultHome = SignInPage();

  if (userData != null) {
    try {
      var user = json.decode(userData);
      if (user['role'] == 'parent') {
        defaultHome = ParentHomePage(parentId: user['userId']);
      } else if (user['role'] == 'etudiant') {
        defaultHome = EtudiantHomePage(etudiantId: user['userId']);
      }
    } catch (e) {
      print('Erreur lors du décodage des données utilisateur: $e');
    }
  }

  runApp(MyApp(defaultHome: defaultHome));
}

class MyApp extends StatelessWidget {
  final Widget defaultHome;

  const MyApp({Key? key, required this.defaultHome}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Flutter App',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,

      home: defaultHome,
      routes: {
        '/signup': (context) => SignUpPage(),
        '/signin': (context) => SignInPage(),
        // Tu peux ajouter d'autres routes si besoin
      },
    );
  }
}
