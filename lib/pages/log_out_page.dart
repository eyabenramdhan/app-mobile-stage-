import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../pages/sign_in_page.dart'; // ajuste le chemin selon ton projet

Future<void> logout(BuildContext context) async {
  final prefs = await SharedPreferences.getInstance();

  await prefs.remove('jwt_token'); // supprime le token
  await prefs.remove('user'); // supprime les infos utilisateur

  Navigator.pushAndRemoveUntil(
    context,
    MaterialPageRoute(builder: (context) => SignInPage()),
    (Route<dynamic> route) => false, // empêche le retour arrière
  );
}
