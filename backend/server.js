const express = require('express');
const mongoose = require('mongoose');
const cors = require('cors');
const jwt = require('jsonwebtoken');
const emailExistence = require('email-existence');
const nodemailer = require('nodemailer');
const crypto = require('crypto');

const app = express();
app.use(cors());
app.use(express.json());

// === Connexion MongoDB ===
mongoose.connect('mongodb+srv://eya:eya123@cluster0.ojvyoxb.mongodb.net/flutterapp?retryWrites=true&w=majority')
  .then(() => console.log("✅ MongoDB connecté"))
  .catch(err => console.error("❌ Erreur MongoDB :", err));

// === Schemas ===
const StudySchema = new mongoose.Schema({
  parentId: String,
  studentId: String,
  name: String,
  pricePer4: Number,
  sessions: [String],
  isPaid: { type: Boolean, default: false },
  lastPaidSessionIndex: { type: Number, default: 0 }
});
const Study = mongoose.model('Study', StudySchema);

const UserSchema = new mongoose.Schema({
  email: String,
  password: String, // ⚠️ à hasher plus tard
  role: String, // "parent" ou "etudiant"
  parentId: String, // si étudiant : parentId != null
  isVerified: { type: Boolean, default: false },
  verificationToken: String
});
const User = mongoose.model('User', UserSchema);
// === Middleware ===
function verifyToken(req, res, next) {
  const token = req.headers.authorization?.split(' ')[1];
  if (!token) return res.status(401).json({ error: 'Token manquant' });

  jwt.verify(token, 'secretkey', (err, decoded) => {
    if (err) return res.status(403).json({ error: 'Token invalide' });
    req.user = decoded;
    next();
  });
}

// === Configuration Nodemailer ===
const transporter = nodemailer.createTransport({
  service: 'gmail',
  auth: {
    user: 'eya.benramdhan@enis.tn',
    pass: 'gxta fclw iioi vmdu' // mot de passe application
  }
});
const SpecificSessionSchema = new mongoose.Schema({
  studentId: String,   // ou ObjectId si tu veux référencer User
  name: { type: String, required: true },
  dateTime: { type: Date, required: true }, // ⚠️ mets bien Date, pas String
  price: { type: Number, required: true },
  isPaid: { type: Boolean, default: false }
});

const SpecificSession = mongoose.model('SpecificSession', SpecificSessionSchema);


// === Routes Auth ===
app.post('/signup', async (req, res) => {
  const { email, password, role, parentId } = req.body;
  try {
    const existing = await User.findOne({ email });
    if (existing) return res.status(400).json({ error: "Utilisateur déjà existant" });

    const emailRegex = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
    if (!emailRegex.test(email)) return res.status(400).json({ error: "Format d'email invalide" });

    emailExistence.check(email, async (err, result) => {
      if (err || !result) return res.status(400).json({ error: "Email inexistant ou invalide" });

      const verificationToken = crypto.randomBytes(32).toString('hex');
      const user = new User({
        email,
        password,
        role,
        parentId: role === "etudiant" ? parentId : null,
        verificationToken
      });
      await user.save();

      const verificationUrl = `http://192.168.1.11:3000/verify-email/${verificationToken}`;
      await transporter.sendMail({
        from: '"App Cours" <eya.benramdhan@enis.tn>',
        to: email,
        subject: 'Vérification de votre compte',
        html: `
          <p>Bonjour,</p>
          <p>Merci pour votre inscription. Cliquez sur le lien ci-dessous pour activer votre compte :</p>
          <a href="${verificationUrl}">${verificationUrl}</a>
        `
      });

      res.json({ message: "Compte créé. Vérifiez votre email pour l’activer." });
    });
  } catch (err) {
    console.error(err);
    res.status(500).json({ error: "Erreur serveur" });
  }
});

// === Vérification Email ===
app.get('/verify-email/:token', async (req, res) => {
  try {
    const user = await User.findOne({ verificationToken: req.params.token });
    if (!user) return res.status(400).send("Lien invalide ou expiré.");

    user.isVerified = true;
    user.verificationToken = undefined;
    await user.save();
    res.send("✅ Votre compte a été vérifié avec succès !");
  } catch (err) {
    console.error(err);
    res.status(500).send("Erreur serveur.");
  }
});

// === Routes Études et Paiement ===
app.get('/studies/:studentId', verifyToken, async (req, res) => {
  const studies = await Study.find({ studentId: req.params.studentId });
  res.json(studies);
});

app.get('/parent/studies/:parentId', verifyToken, async (req, res) => {
  const studies = await Study.find({ parentId: req.params.parentId });
  res.json(studies);
});

app.post('/studies', verifyToken, async (req, res) => {
  const study = new Study(req.body);
  await study.save();
  res.json(study);
});

app.put('/studies/:id/addSession', verifyToken, async (req, res) => {
  try {
    const study = await Study.findById(req.params.id);
    if (!study) return res.status(404).json({ error: "Étude non trouvée" });

    const { dateTime } = req.body;
    if (!dateTime) return res.status(400).json({ error: "dateTime manquant" });

    const sessionDate = new Date(dateTime);
    if (isNaN(sessionDate.getTime())) return res.status(400).json({ error: "Format de date invalide" });

    study.sessions.push(sessionDate.toISOString());
    await study.save();
    res.json(study);
  } catch (err) {
    console.error(err);
    res.status(500).json({ error: "Erreur serveur" });
  }
});

app.get('/parent/children/:parentId', verifyToken, async (req, res) => {
  const children = await User.find({ parentId: req.params.parentId, role: "etudiant" });
  res.json(children);
});

app.put('/studies/:id/pay', verifyToken, async (req, res) => {
  try {
    const study = await Study.findById(req.params.id);
    if (!study) return res.status(404).json({ error: "Étude non trouvée" });

    const unpaidCount = study.sessions.length - study.lastPaidSessionIndex;
    if (unpaidCount < 4) {
      return res.status(400).json({ error: "Moins de 4 séances non payées : paiement impossible" });
    }

    // ✅ Ne pas dépasser le nombre total de sessions
    study.lastPaidSessionIndex = Math.min(
      study.lastPaidSessionIndex + 4,
      study.sessions.length
    );

    study.isPaid = study.lastPaidSessionIndex >= study.sessions.length;
    await study.save();

    res.json({ message: "Paiement de 4 séances effectué", study });
  } catch (err) {
    console.error(err);
    res.status(500).json({ error: "Erreur serveur" });
  }
});


// === Route de connexion ===
app.post('/login', async (req, res) => {
  const { email, password } = req.body;
  try {
    const user = await User.findOne({ email });
    if (!user) return res.status(400).json({ error: "Utilisateur introuvable" });

    if (!user.isVerified) {
      return res.status(403).json({ error: "Veuillez vérifier votre email avant de vous connecter." });
    }

    if (user.password !== password) {
      return res.status(400).json({ error: "Mot de passe incorrect" });
    }

    const token = jwt.sign(
      { userId: user._id, role: user.role },
      'secretkey',
      { expiresIn: '1h' }
    );

    res.json({ token, role: user.role, userId: user._id });
  } catch (err) {
    console.error(err);
    res.status(500).json({ error: "Erreur serveur" });
  }
});
app.delete('/studies/:id/sessions/:index', verifyToken, async (req, res) => {
  try {
    const study = await Study.findById(req.params.id);
    if (!study) return res.status(404).json({ error: "Étude non trouvée" });

    const index = parseInt(req.params.index, 10);
    if (index < 0 || index >= study.sessions.length) {
      return res.status(400).json({ error: "Index invalide" });
    }

    study.sessions.splice(index, 1);
    await study.save();

    res.json({ message: "Séance supprimée", study });
  } catch (err) {
    console.error(err);
    res.status(500).json({ error: "Erreur serveur" });
  }
});
app.delete('/studies/:id/sessions', verifyToken, async (req, res) => {
  try {
    const { indexes } = req.body; // tableau des indexes à supprimer
    const study = await Study.findById(req.params.id);
    if (!study) return res.status(404).json({ error: "Étude non trouvée" });

    study.sessions = study.sessions.filter((_, i) => !indexes.includes(i));
    await study.save();

    res.json({ message: "Séances supprimées", study });
  } catch (err) {
    console.error(err);
    res.status(500).json({ error: "Erreur serveur" });
  }
});
app.delete('/studies/:id/all-sessions', verifyToken, async (req, res) => {
  try {
    const study = await Study.findById(req.params.id);
    if (!study) return res.status(404).json({ error: "Étude non trouvée" });

    study.sessions = [];
    study.lastPaidSessionIndex = 0;
    study.isPaid = false;

    await study.save();
    res.json({ message: "Toutes les séances supprimées", study });
  } catch (err) {
    console.error(err);
    res.status(500).json({ error: "Erreur serveur" });
  }
});
app.post('/specific-sessions', verifyToken, async (req, res) => {
  try {
    console.log("📥 Données reçues:", req.body); // DEBUG
    const session = new SpecificSession(req.body);
    await session.save();
    res.json(session);
  } catch (err) {
    console.error("Erreur MongoDB:", err.message);
    res.status(500).json({ error: err.message });
  }
});

app.get('/specific-sessions/:studentId', verifyToken, async (req, res) => {
  try {
    const sessions = await SpecificSession.find({ studentId: req.params.studentId });
    res.json(sessions);
  } catch (err) {
    res.status(500).json({ error: "Erreur récupération séances spécifiques" });
  }
});
app.put('/specific-sessions/:id/pay', verifyToken, async (req, res) => {
  try {
    const session = await SpecificSession.findById(req.params.id);
    if (!session) return res.status(404).json({ error: "Séance non trouvée" });
    session.isPaid = true;
    await session.save();
    res.json({ message: "Séance payée", session });
  } catch (err) {
    res.status(500).json({ error: "Erreur paiement séance spécifique" });
  }
});


// === Lancement serveur ===
app.listen(3000, '0.0.0.0', () => {
  console.log("🚀 Serveur en écoute sur le port 3000");
});
