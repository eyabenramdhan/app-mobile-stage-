import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'log_out_page.dart';

class EtudiantHomePage extends StatefulWidget {
  final String etudiantId;

  const EtudiantHomePage({required this.etudiantId});

  @override
  _EtudiantHomePageState createState() => _EtudiantHomePageState();
}

class _EtudiantHomePageState extends State<EtudiantHomePage> {
  static const String baseUrl = "http://192.168.1.11:3000";

  Future<List> fetchStudies() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('jwt_token') ?? '';

    final response = await http.get(
      Uri.parse('$baseUrl/studies/${widget.etudiantId}'),
      headers: {'Authorization': 'Bearer $token'},
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    } else {
      throw Exception("Impossible de charger les études");
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Accueil Étudiant"),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: "Déconnexion",
            onPressed:
                () => logout(context), // Appelle la fonction de déconnexion
          ),
        ],
      ),
      body: FutureBuilder<List>(
        future: fetchStudies(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          } else if (snapshot.hasError) {
            return Center(child: Text("Erreur: ${snapshot.error}"));
          } else if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return const Center(child: Text("Aucune matière enregistrée."));
          }

          final studies = snapshot.data!;
          return ListView(
            children:
                studies.map<Widget>((study) {
                  List sessions = study['sessions'] ?? [];
                  bool isPaid = study['isPaid'] ?? false;

                  return Card(
                    child: ExpansionTile(
                      title: Text(
                        "${study['name']} (${sessions.length} séances)",
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text("${study['pricePer4']} dt pour 4 séances"),
                          if (sessions.length >= 4 && !isPaid)
                            const Text(
                              "⚠ Paiement en attente",
                              style: TextStyle(color: Colors.red),
                            ),
                        ],
                      ),
                      children:
                          sessions.map<Widget>((date) {
                            DateTime dt = DateTime.parse(date);
                            return ListTile(
                              title: Text(
                                DateFormat(
                                  'yyyy-MM-dd HH:mm',
                                ).format(dt.toLocal()),
                              ),
                            );
                          }).toList(),
                    ),
                  );
                }).toList(),
          );
        },
      ),
    );
  }
}
