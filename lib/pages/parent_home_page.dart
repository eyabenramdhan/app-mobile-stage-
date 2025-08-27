import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/intl.dart';
import 'log_out_page.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

class ParentHomePage extends StatefulWidget {
  final String parentId;
  const ParentHomePage({required this.parentId});

  @override
  State<ParentHomePage> createState() => _ParentHomePageState();
}

class _ParentHomePageState extends State<ParentHomePage> {
  static const String baseUrl = "http://192.168.1.11:3000";
  List<Map<String, dynamic>> studies = [];

  // === États pour la suppression multiple ===
  bool isSelectionMode = false;
  Set<int> selectedIndexes = {};

  Future<String?> _getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('token');
  }

  // === Récupérer enfants ===
  Future<List> fetchChildren() async {
    final token = await _getToken();
    if (token == null) throw Exception("Token manquant");

    final response = await http.get(
      Uri.parse('$baseUrl/parent/children/${widget.parentId}'),
      headers: {'Authorization': 'Bearer $token'},
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    } else {
      throw Exception("Impossible de charger les enfants");
    }
  }

  // === Ajouter une séance ===
  Future<void> _addSession(String studyId, DateTime dateTime) async {
    final token = await _getToken();
    if (token == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Token manquant, veuillez vous reconnecter")),
      );
      return;
    }

    final response = await http.put(
      Uri.parse('$baseUrl/studies/$studyId/addSession'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({"dateTime": dateTime.toIso8601String()}),
    );

    if (response.statusCode == 200) {
      setState(() {});
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Erreur lors de l'ajout de la séance")),
      );
    }
  }

  // === Dialog ajout séance ===
  void _showAddSessionDialog(String studyId) async {
    DateTime? pickedDate = await showDatePicker(
      context: context,
      initialDate: DateTime.now().add(Duration(days: 1)),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(Duration(days: 365)),
    );
    if (pickedDate == null) return;

    TimeOfDay? pickedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: 14, minute: 0),
    );
    if (pickedTime == null) return;

    DateTime fullDateTime = DateTime(
      pickedDate.year,
      pickedDate.month,
      pickedDate.day,
      pickedTime.hour,
      pickedTime.minute,
    );

    await _addSession(studyId, fullDateTime);
  }

  // === Récupérer matières ===
  Future<List> fetchStudies(String studentId) async {
    final token = await _getToken();
    if (token == null) throw Exception("Token manquant");

    final response = await http.get(
      Uri.parse('$baseUrl/studies/$studentId'),
      headers: {'Authorization': 'Bearer $token'},
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    } else {
      throw Exception("Impossible de charger les études");
    }
  }

  // === Paiement 4 séances ===
  Future<void> _payForStudy(String studyId) async {
    final token = await _getToken();
    if (token == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Token manquant, veuillez vous reconnecter")),
      );
      return;
    }

    final response = await http.put(
      Uri.parse('$baseUrl/studies/$studyId/pay'),
      headers: {'Authorization': 'Bearer $token'},
    );

    if (response.statusCode == 200) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("Paiement de 4 séances effectué")));
      setState(() {});
    } else {
      final error = jsonDecode(response.body)['error'] ?? "Erreur inconnue";
      if (error.contains("Moins de 4 séances")) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              "Il reste moins de 4 séances non payées. Paiement par bloc de 4 uniquement.",
            ),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Erreur lors du paiement : $error")),
        );
      }
    }
  }

  // === Ajouter matière ===
  void _addStudy(
    String studentId,
    TextEditingController nameCtrl,
    TextEditingController priceCtrl,
  ) async {
    if (nameCtrl.text.isEmpty || priceCtrl.text.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("Champs requis")));
      return;
    }

    final token = await _getToken();
    if (token == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Token manquant, veuillez vous reconnecter")),
      );
      return;
    }

    final response = await http.post(
      Uri.parse('$baseUrl/studies'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        "name": nameCtrl.text.trim(),
        "pricePer4": double.tryParse(priceCtrl.text.trim()) ?? 0.0,
        "parentId": widget.parentId,
        "studentId": studentId,
        "isPaid": false,
        "sessions": [],
      }),
    );

    if (response.statusCode == 200 || response.statusCode == 201) {
      nameCtrl.clear();
      priceCtrl.clear();
      setState(() {});
    } else {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("Erreur d'ajout")));
    }
  }

  // === Supprimer une séance ===
  Future<void> _deleteSession(String studyId, int index) async {
    final token = await _getToken();
    final response = await http.delete(
      Uri.parse('$baseUrl/studies/$studyId/sessions/$index'),
      headers: {'Authorization': 'Bearer $token'},
    );

    if (response.statusCode == 200) {
      setState(() {});
    } else {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("Erreur suppression séance")));
    }
  }

  // === Supprimer plusieurs séances sélectionnées ===
  Future<void> _deleteSelectedSessions(String studyId) async {
    final token = await _getToken();
    if (token == null) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: Text("Confirmation"),
            content: Text(
              "Voulez-vous vraiment supprimer les séances sélectionnées ?",
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text("Annuler"),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text("Supprimer"),
              ),
            ],
          ),
    );

    if (confirm != true) return;

    final response = await http.delete(
      Uri.parse('$baseUrl/studies/$studyId/sessions'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({"indexes": selectedIndexes.toList()}),
    );

    if (response.statusCode == 200) {
      setState(() {
        isSelectionMode = false;
        selectedIndexes.clear();
      });
    } else {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("Erreur suppression multiples")));
    }
  }

  // === Export PDF ===
  Future<void> _printSessions(
    String studyName,
    List sessions,
    int lastPaidIndex,
  ) async {
    final pdf = pw.Document();
    pdf.addPage(
      pw.Page(
        build: (pw.Context context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                "Liste des séances de $studyName",
                style: pw.TextStyle(
                  fontSize: 18,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.SizedBox(height: 10),
              ...List.generate(sessions.length, (i) {
                DateTime dt = DateTime.parse(sessions[i]);
                String formatted = DateFormat(
                  'dd/MM/yyyy HH:mm',
                ).format(dt.toLocal());
                bool isPaid = i < lastPaidIndex;
                return pw.Text(
                  "$formatted - ${isPaid ? "✅ Payée" : "❌ Non payée"}",
                );
              }),
            ],
          );
        },
      ),
    );

    await Printing.layoutPdf(onLayout: (format) async => pdf.save());
  }

  // === Ajouter enfant ===
  void _showAddChildDialog() {
    final _emailController = TextEditingController();
    final _passwordController = TextEditingController();

    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: Text("Ajouter un enfant"),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: _emailController,
                  decoration: InputDecoration(labelText: "Email"),
                ),
                TextField(
                  controller: _passwordController,
                  decoration: InputDecoration(labelText: "Mot de passe"),
                  obscureText: true,
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () async {
                  final email = _emailController.text.trim();
                  final password = _passwordController.text.trim();

                  if (email.isEmpty || password.isEmpty) {
                    ScaffoldMessenger.of(
                      context,
                    ).showSnackBar(SnackBar(content: Text("Champs requis")));
                    return;
                  }

                  final token = await _getToken();
                  if (token == null) {
                    ScaffoldMessenger.of(
                      context,
                    ).showSnackBar(SnackBar(content: Text("Token manquant")));
                    return;
                  }

                  final response = await http.post(
                    Uri.parse('$baseUrl/signup'),
                    headers: {
                      'Content-Type': 'application/json',
                      'Authorization': 'Bearer $token',
                    },
                    body: jsonEncode({
                      'email': email,
                      'password': password,
                      'parentId': widget.parentId,
                      'role': 'etudiant',
                    }),
                  );

                  if (response.statusCode == 200) {
                    Navigator.of(context).pop();
                    setState(() {});
                  } else {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text("Erreur lors de la création")),
                    );
                  }
                },
                child: Text("Créer"),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text("Annuler"),
              ),
            ],
          ),
    );
  }

  // ===  SÉANCES SPÉCIFIQUES ===
  Future<List<Map<String, dynamic>>> fetchSpecificSessions(
    String studentId,
  ) async {
    final token = await _getToken();
    if (token == null) throw Exception("Token manquant");

    final url = '$baseUrl/specific-sessions/$studentId';
    print("Fetching specific sessions: $url");

    final response = await http.get(
      Uri.parse(url),
      headers: {'Authorization': 'Bearer $token'},
    );

    print("Status code: ${response.statusCode}");
    print("Response body: ${response.body}");

    if (response.statusCode == 200) {
      final List data = jsonDecode(response.body);
      return data.map((e) => Map<String, dynamic>.from(e)).toList();
    } else if (response.statusCode == 404) {
      // retourne simplement une liste vide si aucune séance
      return [];
    } else {
      throw Exception(
        "Erreur récupération séances spécifiques: ${response.statusCode}",
      );
    }
  }

  Future<void> addSpecificSession(
    String studentId,
    String name,
    DateTime dateTime,
    double price,
  ) async {
    final token = await _getToken();
    if (token == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("Token manquant")));
      return;
    }
    final response = await http.post(
      Uri.parse('$baseUrl/specific-sessions'),
      headers: {
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'studentId': studentId,
        'name': name,
        'dateTime': dateTime.toIso8601String(),
        'price': price,
      }),
    );
    if (response.statusCode == 200 || response.statusCode == 201) {
      setState(() {});
    } else {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("Erreur ajout séance spécifique")));
    }
  }

  Future<void> paySpecificSession(String sessionId) async {
    final token = await _getToken();
    if (token == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("Token manquant")));
      return;
    }
    final response = await http.put(
      Uri.parse('$baseUrl/specific-sessions/$sessionId/pay'),
      headers: {'Authorization': 'Bearer $token'},
    );
    if (response.statusCode == 200)
      setState(() {});
    else
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("Erreur paiement spécifique")));
  }

  void _showAddSpecificSessionDialog(String studentId) async {
    final _nameCtrl = TextEditingController();
    final _priceCtrl = TextEditingController();
    DateTime? selectedDate;
    TimeOfDay? selectedTime;

    await showDialog(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: Text("Nouvelle séance spécifique"),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: _nameCtrl,
                  decoration: InputDecoration(labelText: "Nom"),
                ),
                TextField(
                  controller: _priceCtrl,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(labelText: "Prix"),
                ),
                ElevatedButton(
                  onPressed: () async {
                    selectedDate = await showDatePicker(
                      context: context,
                      initialDate: DateTime.now(),
                      firstDate: DateTime(2023),
                      lastDate: DateTime(2100),
                    );
                    if (selectedDate != null) {
                      selectedTime = await showTimePicker(
                        context: context,
                        initialTime: TimeOfDay.now(),
                      );
                    }
                  },
                  child: Text("Choisir date et heure"),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () async {
                  if (_nameCtrl.text.isEmpty ||
                      _priceCtrl.text.isEmpty ||
                      selectedDate == null ||
                      selectedTime == null)
                    return;
                  DateTime fullDate = DateTime(
                    selectedDate!.year,
                    selectedDate!.month,
                    selectedDate!.day,
                    selectedTime!.hour,
                    selectedTime!.minute,
                  );
                  await addSpecificSession(
                    studentId,
                    _nameCtrl.text.trim(),
                    fullDate,
                    double.parse(_priceCtrl.text),
                  );
                  Navigator.pop(ctx);
                },
                child: Text("Ajouter"),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text("Annuler"),
              ),
            ],
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text("Parent : Mes enfants"),
        actions: [
          IconButton(
            icon: Icon(Icons.logout),
            tooltip: "Déconnexion",
            onPressed: () => logout(context),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _showAddChildDialog,
        child: Icon(Icons.add),
        tooltip: "Ajouter un enfant",
      ),
      body: FutureBuilder<List>(
        future: fetchChildren(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting)
            return Center(child: CircularProgressIndicator());
          if (snapshot.hasError)
            return Center(child: Text("Erreur : ${snapshot.error}"));

          final children = snapshot.data ?? [];
          if (children.isEmpty)
            return Center(child: Text("Aucun enfant trouvé"));

          return ListView(
            children:
                children.map<Widget>((child) {
                  final _studyNameController = TextEditingController();
                  final _priceController = TextEditingController();

                  return Card(
                    margin: EdgeInsets.all(8),
                    child: ExpansionTile(
                      title: Text("👦 ${child['email']}"),
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(12.0),
                          child: Column(
                            children: [
                              TextField(
                                controller: _studyNameController,
                                decoration: InputDecoration(
                                  labelText: "Nom matière",
                                ),
                              ),
                              TextField(
                                controller: _priceController,
                                keyboardType: TextInputType.number,
                                decoration: InputDecoration(
                                  labelText: "Prix pour 4 séances",
                                ),
                              ),
                              ElevatedButton(
                                onPressed:
                                    () => _addStudy(
                                      child['_id'],
                                      _studyNameController,
                                      _priceController,
                                    ),
                                child: Text("Ajouter matière"),
                              ),
                              FutureBuilder<List>(
                                future: fetchStudies(child['_id']),
                                builder: (context, snapshot) {
                                  if (!snapshot.hasData)
                                    return CircularProgressIndicator();
                                  final studies = snapshot.data!;
                                  if (studies.isEmpty)
                                    return Text("Aucune matière.");

                                  return Column(
                                    children:
                                        studies.map<Widget>((study) {
                                          List sessions =
                                              study['sessions'] ?? [];
                                          int lastPaidIndex =
                                              study['lastPaidSessionIndex'] ??
                                              0;
                                          int unpaidSessions =
                                              sessions.length - lastPaidIndex;

                                          return ExpansionTile(
                                            title: Text(
                                              "${study['name']} (${sessions.length} séances)",
                                            ),
                                            subtitle: Text(
                                              "${study['pricePer4']} dt pour 4 séances",
                                            ),
                                            children: [
                                              if (unpaidSessions >= 4) ...[
                                                Text(
                                                  "⛔ Paiement requis : ${study['pricePer4']} dt",
                                                  style: TextStyle(
                                                    color: Colors.red,
                                                  ),
                                                ),
                                                ElevatedButton(
                                                  onPressed:
                                                      () => _payForStudy(
                                                        study['_id'],
                                                      ),
                                                  child: Text(
                                                    "Payer 4 séances",
                                                  ),
                                                ),
                                              ],
                                              ElevatedButton(
                                                onPressed:
                                                    () => _showAddSessionDialog(
                                                      study['_id'],
                                                    ),
                                                child: Text("Ajouter séance"),
                                              ),
                                              // --- Système de suppression ---
                                              if (!isSelectionMode) ...[
                                                ElevatedButton.icon(
                                                  onPressed:
                                                      () => setState(
                                                        () =>
                                                            isSelectionMode =
                                                                true,
                                                      ),
                                                  icon: Icon(Icons.delete),
                                                  label: Text("Supprimer"),
                                                  style:
                                                      ElevatedButton.styleFrom(
                                                        backgroundColor:
                                                            Colors.red,
                                                      ),
                                                ),
                                              ] else ...[
                                                Row(
                                                  children: [
                                                    ElevatedButton(
                                                      onPressed: () {
                                                        setState(() {
                                                          if (selectedIndexes
                                                                  .length ==
                                                              sessions.length)
                                                            selectedIndexes
                                                                .clear();
                                                          else
                                                            selectedIndexes =
                                                                Set.from(
                                                                  List.generate(
                                                                    sessions
                                                                        .length,
                                                                    (i) => i,
                                                                  ),
                                                                );
                                                        });
                                                      },
                                                      child: Text(
                                                        "Tout sélectionner",
                                                      ),
                                                    ),
                                                    SizedBox(width: 10),
                                                    ElevatedButton(
                                                      onPressed:
                                                          selectedIndexes
                                                                  .isEmpty
                                                              ? null
                                                              : () =>
                                                                  _deleteSelectedSessions(
                                                                    study['_id'],
                                                                  ),
                                                      child: Text(
                                                        "Supprimer sélection",
                                                      ),
                                                      style:
                                                          ElevatedButton.styleFrom(
                                                            backgroundColor:
                                                                Colors.red,
                                                          ),
                                                    ),
                                                    SizedBox(width: 10),
                                                    ElevatedButton(
                                                      onPressed:
                                                          () => setState(() {
                                                            isSelectionMode =
                                                                false;
                                                            selectedIndexes
                                                                .clear();
                                                          }),
                                                      child: Text("Annuler"),
                                                    ),
                                                  ],
                                                ),
                                              ],
                                              ElevatedButton.icon(
                                                onPressed:
                                                    () => _printSessions(
                                                      study['name'],
                                                      sessions,
                                                      lastPaidIndex,
                                                    ),
                                                icon: Icon(
                                                  Icons.picture_as_pdf,
                                                ),
                                                label: Text("Imprimer séances"),
                                              ),
                                              Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: List.generate(sessions.length, (
                                                  i,
                                                ) {
                                                  DateTime dt = DateTime.parse(
                                                    sessions[i],
                                                  );
                                                  String formatted = DateFormat(
                                                    'dd/MM/yyyy HH:mm',
                                                  ).format(dt.toLocal());
                                                  bool isPaidSession =
                                                      i < lastPaidIndex;

                                                  return ListTile(
                                                    leading:
                                                        isSelectionMode
                                                            ? Checkbox(
                                                              value:
                                                                  selectedIndexes
                                                                      .contains(
                                                                        i,
                                                                      ),
                                                              onChanged: (val) {
                                                                setState(() {
                                                                  if (val ==
                                                                      true)
                                                                    selectedIndexes
                                                                        .add(i);
                                                                  else
                                                                    selectedIndexes
                                                                        .remove(
                                                                          i,
                                                                        );
                                                                });
                                                              },
                                                            )
                                                            : Icon(
                                                              isPaidSession
                                                                  ? Icons
                                                                      .check_circle
                                                                  : Icons
                                                                      .radio_button_unchecked,
                                                              color:
                                                                  isPaidSession
                                                                      ? Colors
                                                                          .green
                                                                      : Colors
                                                                          .grey,
                                                            ),
                                                    title: Text(formatted),
                                                    trailing:
                                                        isSelectionMode
                                                            ? null
                                                            : IconButton(
                                                              icon: Icon(
                                                                Icons.delete,
                                                                color:
                                                                    Colors.red,
                                                              ),
                                                              onPressed:
                                                                  () => _deleteSession(
                                                                    study['_id'],
                                                                    i,
                                                                  ),
                                                            ),
                                                  );
                                                }),
                                              ),
                                            ],
                                          );
                                        }).toList(),
                                  );
                                },
                              ),
                              // --- Widget pour les séances spécifiques ---
                              FutureBuilder<List>(
                                future: fetchSpecificSessions(child['_id']),
                                builder: (context, snapshot) {
                                  if (!snapshot.hasData) return SizedBox();
                                  final sessions = snapshot.data!;
                                  return ExpansionTile(
                                    title: Text(
                                      "📌 Séances spécifiques (${sessions.length})",
                                    ),
                                    children: [
                                      ElevatedButton.icon(
                                        icon: Icon(Icons.add),
                                        label: Text(
                                          "Ajouter séance spécifique",
                                        ),
                                        onPressed:
                                            () => _showAddSpecificSessionDialog(
                                              child['_id'],
                                            ),
                                      ),
                                      ...sessions.map((s) {
                                        final isPaid = s['isPaid'] == true;
                                        final dt = DateTime.parse(
                                          s['dateTime'],
                                        );
                                        final formatted = DateFormat(
                                          'dd/MM/yyyy HH:mm',
                                        ).format(dt.toLocal());
                                        return ListTile(
                                          leading: Icon(
                                            isPaid
                                                ? Icons.check_circle
                                                : Icons.radio_button_unchecked,
                                            color:
                                                isPaid
                                                    ? Colors.green
                                                    : Colors.grey,
                                          ),
                                          title: Text(
                                            "${s['name']} - $formatted",
                                          ),
                                          subtitle: Text("${s['price']} dt"),
                                          trailing:
                                              isPaid
                                                  ? null
                                                  : ElevatedButton(
                                                    onPressed:
                                                        () =>
                                                            paySpecificSession(
                                                              s['_id'],
                                                            ),
                                                    child: Text("Payer"),
                                                  ),
                                        );
                                      }).toList(),
                                    ],
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
          );
        },
      ),
    );
  }
}
