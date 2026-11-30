import 'dart:convert';
import 'dart:math' as math;
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

const kBlue = Color(0xFF4285F4);
const kRed = Color(0xFFEA4335);
const kYellow = Color(0xFFFBBC04);
const kGreen = Color(0xFF34A853);

class Cat {
  final String name;
  final IconData icon;
  final Color color;
  const Cat(this.name, this.icon, this.color);
}

const cats = [
  Cat('Food', Icons.restaurant_outlined, kRed),
  Cat('Transport', Icons.directions_bus_outlined, kBlue),
  Cat('Bills', Icons.receipt_long_outlined, kYellow),
  Cat('Fun', Icons.movie_outlined, kGreen),
  Cat('Shopping', Icons.shopping_bag_outlined, Color(0xFFA142F4)),
  Cat('Health', Icons.favorite_border, Color(0xFFFF6D01)),
  Cat('Other', Icons.grid_view_outlined, Color(0xFF9AA0A6)),
];

const currencies = <String, String>{
  'USD': r'$', 'NGN': '₦', 'GBP': '£', 'EUR': '€', 'GHS': 'GH₵',
  'KES': 'KSh', 'ZAR': 'R', 'TZS': 'TSh', 'UGX': 'USh', 'XOF': 'CFA',
  'EGP': 'E£', 'MAD': 'MAD', 'ETB': 'Br', 'INR': '₹', 'PKR': 'Rs',
  'CNY': 'CN¥', 'JPY': '¥', 'KRW': '₩', 'IDR': 'Rp', 'PHP': '₱',
  'SGD': r'S$', 'AED': 'AED', 'SAR': 'SAR', 'TRY': '₺', 'RUB': '₽',
  'CAD': r'CA$', 'AUD': r'A$', 'BRL': r'R$', 'MXN': r'MX$', 'CHF': 'CHF',
};

class Expense {
  final int id;
  final double amount;
  final int cat;
  final String note;
  final DateTime date;
  Expense(this.id, this.amount, this.cat, this.note, this.date);
  Map<String, dynamic> toJson() => {
        'id': id,
        'a': amount,
        'c': cat,
        'n': note,
        'd': date.millisecondsSinceEpoch,
      };
  factory Expense.fromJson(Map<String, dynamic> j) => Expense(
        j['id'] as int,
        (j['a'] as num).toDouble(),
        j['c'] as int,
        j['n'] as String,
        DateTime.fromMillisecondsSinceEpoch(j['d'] as int),
      );
}

class Store extends ChangeNotifier {
  late SharedPreferences p;
  bool ready = false, locked = true, bio = false, dark = false, onboarded = false;
  String? email, pinHash;
  String currency = 'USD';
  double? budget;
  List<Expense> items = [];

  Future<void> load() async {
    p = await SharedPreferences.getInstance();
    email = p.getString('email');
    pinHash = p.getString('pin');
    bio = p.getBool('bio') ?? false;
    dark = p.getBool('dark') ?? false;
    onboarded = p.getBool('onb') ?? false;
    currency = p.getString('cur') ?? 'USD';
    budget = p.getDouble('budget');
    final raw = p.getString('items');
    if (raw != null) {
      items = (jsonDecode(raw) as List)
          .map((e) => Expense.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    }
    ready = true;
    notifyListeners();
  }

  String _hash(String pin) => sha256.convert(utf8.encode('moneylog$pin')).toString();
  bool checkPin(String pin) => _hash(pin) == pinHash;
  void unlock() { locked = false; notifyListeners(); }
  void lock() { locked = true; notifyListeners(); }
  void setEmail(String e) { email = e; p.setString('email', e); notifyListeners(); }
  void setPin(String pin) { pinHash = _hash(pin); p.setString('pin', pinHash!); notifyListeners(); }
  void setBio(bool v) { bio = v; p.setBool('bio', v); notifyListeners(); }
  void setDark(bool v) { dark = v; p.setBool('dark', v); notifyListeners(); }
  void setCurrency(String c) { currency = c; p.setString('cur', c); notifyListeners(); }
  void setBudget(double? v) {
    budget = v;
    if (v == null) { p.remove('budget'); } else { p.setDouble('budget', v); }
    notifyListeners();
  }
  void finishOnboarding() { onboarded = true; locked = false; p.setBool('onb', true); notifyListeners(); }
  void _saveItems() {
    p.setString('items', jsonEncode(items.map((e) => e.toJson()).toList()));
    notifyListeners();
  }
  void add(Expense e) { items.add(e); _saveItems(); }
  void remove(int id) { items.removeWhere((e) => e.id == id); _saveItems(); }
  void logout() {
    for (final k in ['email', 'pin', 'bio', 'onb', 'budget']) { p.remove(k); }
    email = null; pinHash = null; bio = false; onboarded = false; budget = null; locked = true;
    notifyListeners();
  }
}

final store = Store();

String money(double v) {
  final parts = v.toStringAsFixed(2).split('.');
  final whole = parts[0].replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => ',');
  final sym = currencies[store.currency] ?? store.currency;
  return '$sym$whole.${parts[1]}';
}

String dayLabel(DateTime d) {
  final n = DateTime.now();
  final diff = DateTime(n.year, n.month, n.day).difference(DateTime(d.year, d.month, d.day)).inDays;
  return diff == 0 ? 'Today' : diff == 1 ? 'Yesterday' : '$diff days ago';
}

Future<bool> bioOk() async {
  try {
    final a = LocalAuthentication();
    if (!await a.isDeviceSupported()) return false;
    return await a.authenticate(localizedReason: 'Confirm it is you');
  } catch (_) {
    return false;
  }
}

void main() => runApp(const MoneylogApp());

ThemeData _theme(Brightness b) => ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: kBlue, brightness: b),
      scaffoldBackgroundColor: b == Brightness.dark ? const Color(0xFF202124) : const Color(0xFFF8F9FA),
    );

class MoneylogApp extends StatelessWidget {
  const MoneylogApp({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (_, __) => MaterialApp(
          title: 'Moneylog',
          debugShowCheckedModeBanner: false,
          themeMode: store.dark ? ThemeMode.dark : ThemeMode.light,
          theme: _theme(Brightness.light),
          darkTheme: _theme(Brightness.dark),
          home: const Gate(),
        ),
      );
}

class Gate extends StatefulWidget {
  const Gate({super.key});
  @override
  State<Gate> createState() => _GateState();
}

class _GateState extends State<Gate> {
  bool splashDone = false;
  @override
  void initState() {
    super.initState();
    Future.wait([store.load(), Future.delayed(const Duration(seconds: 2))])
        .then((_) => setState(() => splashDone = true));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (_, __) {
          if (!splashDone || !store.ready) return const SplashScreen();
          if (store.email == null) return const AuthScreen();
          if (store.pinHash == null) return const PinScreen(setup: true);
          if (!store.onboarded) return const OnboardScreen();
          if (store.locked) return const PinScreen(setup: false);
          return const HomeShell();
        },
      );
}

class Logo extends StatelessWidget {
  final double size;
  const Logo(this.size, {super.key});
  @override
  Widget build(BuildContext context) => ShaderMask(
        shaderCallback: (r) =>
            const LinearGradient(colors: [kBlue, kRed, kYellow, kGreen]).createShader(r),
        child: Text('Moneylog',
            style: GoogleFonts.dancingScript(
                fontSize: size, fontWeight: FontWeight.w700, color: Colors.white)),
      );
}

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Logo(64),
            const SizedBox(height: 8),
            Text('Know where your money goes',
                style: TextStyle(color: Theme.of(context).hintColor)),
          ]),
        ),
      );
}

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});
  @override
  State<AuthScreen> createState() => _AuthState();
}

class _AuthState extends State<AuthScreen> {
  final c = TextEditingController();
  String err = '';
  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              const Logo(48),
              const SizedBox(height: 24),
              TextField(
                controller: c,
                keyboardType: TextInputType.emailAddress,
                decoration: InputDecoration(
                    labelText: 'Email address',
                    errorText: err.isEmpty ? null : err,
                    border: const OutlineInputBorder()),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () {
                    final e = c.text.trim();
                    if (!RegExp(r'^\S+@\S+\.\S+$').hasMatch(e)) {
                      setState(() => err = 'Enter a valid email address');
                    } else {
                      store.setEmail(e);
                    }
                  },
                  child: const Text('Continue'),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Your data is stored on this phone. Email code verification comes in the next update.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Theme.of(context).hintColor, fontSize: 12),
              ),
            ]),
          ),
        ),
      );
}

class PinScreen extends StatefulWidget {
  final bool setup;
  const PinScreen({super.key, required this.setup});
  @override
  State<PinScreen> createState() => _PinState();
}

class _PinState extends State<PinScreen> {
  String pin = '', first = '', err = '';

  @override
  void initState() {
    super.initState();
    if (!widget.setup && store.bio) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _bio());
    }
  }

  Future<void> _bio() async {
    if (await bioOk()) store.unlock();
  }

  void _key(String k) {
    setState(() {
      err = '';
      if (k == '<') {
        if (pin.isNotEmpty) pin = pin.substring(0, pin.length - 1);
      } else if (pin.length < 4) {
        pin += k;
      }
    });
    if (pin.length == 4) _done();
  }

  void _done() {
    if (widget.setup) {
      if (first.isEmpty) {
        setState(() { first = pin; pin = ''; });
      } else if (first == pin) {
        store.setPin(pin);
      } else {
        setState(() { err = 'PINs did not match. Start again'; pin = ''; first = ''; });
      }
    } else if (store.checkPin(pin)) {
      store.unlock();
    } else {
      setState(() { err = 'Wrong PIN, try again'; pin = ''; });
    }
  }

  Widget _btn(String label) => SizedBox(
        width: 76, height: 76,
        child: TextButton(
          onPressed: () => _key(label),
          style: TextButton.styleFrom(shape: const CircleBorder()),
          child: label == '<'
              ? const Icon(Icons.backspace_outlined)
              : Text(label, style: const TextStyle(fontSize: 26)),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final title = !widget.setup ? 'Enter your PIN' : first.isEmpty ? 'Create a 4-digit PIN' : 'Confirm your PIN';
    final showBio = !widget.setup && store.bio;
    return Scaffold(
      body: SafeArea(
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          const Logo(44),
          const SizedBox(height: 16),
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 16),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (var i = 0; i < 4; i++)
              Container(
                margin: const EdgeInsets.all(8), width: 16, height: 16,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: kBlue, width: 2),
                  color: i < pin.length ? kBlue : Colors.transparent,
                ),
              ),
          ]),
          SizedBox(height: 24, child: Text(err, style: const TextStyle(color: kRed))),
          for (final row in [['1', '2', '3'], ['4', '5', '6'], ['7', '8', '9']])
            Row(mainAxisAlignment: MainAxisAlignment.center, children: row.map(_btn).toList()),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            SizedBox(
              width: 76, height: 76,
              child: showBio
                  ? IconButton(icon: const Icon(Icons.fingerprint, size: 34, color: kBlue), onPressed: _bio)
                  : null,
            ),
            _btn('0'),
            _btn('<'),
          ]),
        ]),
      ),
    );
  }
}

class OnboardScreen extends StatefulWidget {
  const OnboardScreen({super.key});
  @override
  State<OnboardScreen> createState() => _OnboardState();
}

class _OnboardState extends State<OnboardScreen> {
  final c = TextEditingController();
  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: ListView(padding: const EdgeInsets.all(24), children: [
            const SizedBox(height: 24),
            Center(child: Icon(Icons.check_circle_outline, size: 64, color: kGreen)),
            const SizedBox(height: 12),
            Text('Almost done', textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 24),
            SwitchListTile(
              secondary: const Icon(Icons.fingerprint),
              title: const Text('Unlock with fingerprint'),
              subtitle: const Text('Your PIN still works as backup'),
              value: store.bio,
              onChanged: (v) async {
                if (!v || await bioOk()) store.setBio(v);
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: c,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                  labelText: 'How much can you spend each month? (optional)',
                  border: OutlineInputBorder()),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () {
                final v = double.tryParse(c.text.replaceAll(',', ''));
                store.setBudget(v != null && v > 0 ? v : null);
                store.finishOnboarding();
              },
              child: const Text('Start'),
            ),
            TextButton(
              onPressed: () { store.setBudget(null); store.finishOnboarding(); },
              child: const Text('Skip, no budget'),
            ),
          ]),
        ),
      );
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int i = 0;
  @override
  Widget build(BuildContext context) {
    final pages = [
      const HomePage(),
      AddPage(onSaved: () => setState(() => i = 0)),
      const InsightsPage(),
      const SettingsPage(),
    ];
    return Scaffold(
      appBar: AppBar(title: const Logo(32), backgroundColor: Colors.transparent),
      body: pages[i],
      bottomNavigationBar: NavigationBar(
        selectedIndex: i,
        onDestinationSelected: (v) => setState(() => i = v),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.add_circle_outline), label: 'Add'),
          NavigationDestination(icon: Icon(Icons.bar_chart), label: 'Insights'),
          NavigationDestination(icon: Icon(Icons.settings_outlined), label: 'Settings'),
        ],
      ),
    );
  }
}

Widget card(String? title, Widget child) => Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (title != null) ...[
            Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
            const SizedBox(height: 8),
          ],
          child,
        ]),
      ),
    );

double sumOf(Iterable<Expense> x) => x.fold(0.0, (a, e) => a + e.amount);

class HomePage extends StatelessWidget {
  const HomePage({super.key});
  @override
  Widget build(BuildContext context) {
    final n = DateTime.now();
    final spent = sumOf(store.items.where((e) => e.date.year == n.year && e.date.month == n.month));
    final b = store.budget;
    final progress = b == null ? 0.0 : (spent / b).clamp(0.0, 1.0).toDouble();
    final recent = [...store.items]..sort((a, b) => b.date.compareTo(a.date));
    return ListView(padding: const EdgeInsets.all(16), children: [
      card(
        'Spent this month',
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(money(spent), style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold)),
          if (b != null) ...[
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: progress, minHeight: 10,
              borderRadius: BorderRadius.circular(5),
              color: progress > .9 ? kRed : progress > .7 ? kYellow : kGreen,
            ),
            const SizedBox(height: 8),
            Text(b - spent >= 0
                ? '${money(b - spent)} left of your ${money(b)} budget'
                : 'Over budget by ${money(spent - b)}'),
          ] else
            const Text('No budget set'),
        ]),
      ),
      card(
        'Recent',
        recent.isEmpty
            ? const Text('No expenses yet. Tap Add to log your first one.')
            : Column(children: [
                for (final e in recent.take(15))
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: CircleAvatar(
                      backgroundColor: cats[e.cat].color.withAlpha(50),
                      child: Icon(cats[e.cat].icon, color: cats[e.cat].color, size: 20),
                    ),
                    title: Text(e.note.isEmpty ? cats[e.cat].name : e.note),
                    subtitle: Text(dayLabel(e.date)),
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      Text(money(e.amount), style: const TextStyle(fontWeight: FontWeight.bold)),
                      IconButton(icon: const Icon(Icons.close, size: 18), onPressed: () => store.remove(e.id)),
                    ]),
                  ),
              ]),
      ),
    ]);
  }
}

class AddPage extends StatefulWidget {
  final VoidCallback onSaved;
  const AddPage({super.key, required this.onSaved});
  @override
  State<AddPage> createState() => _AddState();
}

class _AddState extends State<AddPage> {
  final amt = TextEditingController(), note = TextEditingController();
  int cat = 0;
  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(16), children: [
        card(
          'New expense',
          Column(children: [
            TextField(
              controller: amt,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                  labelText: 'Amount (${store.currency})', border: const OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (var i = 0; i < cats.length; i++)
                ChoiceChip(
                  avatar: Icon(cats[i].icon, size: 18),
                  label: Text(cats[i].name),
                  selected: cat == i,
                  onSelected: (_) => setState(() => cat = i),
                ),
            ]),
            const SizedBox(height: 12),
            TextField(
              controller: note,
              decoration: const InputDecoration(labelText: 'Note (optional)', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () {
                  final v = double.tryParse(amt.text.replaceAll(',', ''));
                  if (v == null || v <= 0) {
                    ScaffoldMessenger.of(context)
                        .showSnackBar(const SnackBar(content: Text('Enter an amount above 0')));
                    return;
                  }
                  store.add(Expense(DateTime.now().millisecondsSinceEpoch, v, cat, note.text.trim(), DateTime.now()));
                  amt.clear();
                  note.clear();
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Expense saved')));
                  widget.onSaved();
                },
                child: const Text('Save expense'),
              ),
            ),
          ]),
        ),
      ]);
}

class DonutPainter extends CustomPainter {
  final List<double> v;
  final Color empty;
  DonutPainter(this.v, this.empty);
  @override
  void paint(Canvas canvas, Size size) {
    final r = Rect.fromCircle(center: size.center(Offset.zero), radius: size.shortestSide / 2 - 12);
    final p = Paint()..style = PaintingStyle.stroke..strokeWidth = 22;
    final t = v.fold(0.0, (a, b) => a + b);
    if (t == 0) {
      p.color = empty;
      canvas.drawArc(r, 0, math.pi * 2, false, p);
      return;
    }
    var s = -math.pi / 2;
    for (var i = 0; i < v.length; i++) {
      if (v[i] <= 0) continue;
      final sw = v[i] / t * math.pi * 2;
      p.color = cats[i].color;
      canvas.drawArc(r, s, sw, false, p);
      s += sw;
    }
  }
  @override
  bool shouldRepaint(covariant CustomPainter old) => true;
}

class LinePainter extends CustomPainter {
  final List<double> pts;
  LinePainter(this.pts);
  @override
  void paint(Canvas canvas, Size size) {
    final top = pts.fold(1.0, (a, b) => math.max(a, b));
    final path = Path();
    for (var i = 0; i < pts.length; i++) {
      final x = i * size.width / (pts.length - 1);
      final y = size.height - 8 - pts[i] / top * (size.height - 16);
      if (i == 0) { path.moveTo(x, y); } else { path.lineTo(x, y); }
    }
    canvas.drawPath(path, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeJoin = StrokeJoin.round
      ..color = kBlue);
  }
  @override
  bool shouldRepaint(covariant CustomPainter old) => true;
}

class InsightsPage extends StatefulWidget {
  const InsightsPage({super.key});
  @override
  State<InsightsPage> createState() => _InsightsState();
}

class _InsightsState extends State<InsightsPage> {
  int range = 30;
  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final L = store.items.where((e) => range == 0 || now.difference(e.date).inDays < range).toList();
    final total = sumOf(L);
    final by = List.generate(cats.length, (i) => L.where((e) => e.cat == i).toList());
    final totals = by.map(sumOf).toList();
    final mx = totals.fold(1.0, (a, b) => math.max(a, b));
    final pts = <double>[];
    var cum = 0.0;
    for (var d = 13; d >= 0; d--) {
      final day = DateTime(now.year, now.month, now.day).subtract(Duration(days: d));
      cum += sumOf(store.items.where((e) =>
          e.date.year == day.year && e.date.month == day.month && e.date.day == day.day));
      pts.add(cum);
    }
    final spentMonth = sumOf(store.items.where((e) => e.date.year == now.year && e.date.month == now.month));
    final b = store.budget;
    return ListView(padding: const EdgeInsets.all(16), children: [
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: SegmentedButton<int>(
          segments: const [
            ButtonSegment(value: 7, label: Text('7 days')),
            ButtonSegment(value: 30, label: Text('30 days')),
            ButtonSegment(value: 0, label: Text('All time')),
          ],
          selected: {range},
          onSelectionChanged: (s) => setState(() => range = s.first),
        ),
      ),
      if (b != null)
        card('Budget progress', Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          LinearProgressIndicator(
              value: (spentMonth / b).clamp(0.0, 1.0).toDouble(),
              minHeight: 10, borderRadius: BorderRadius.circular(5), color: kBlue),
          const SizedBox(height: 8),
          Text('${(spentMonth / b * 100).round()}% of ${money(b)} used this month'),
        ])),
      card(
        'Spending by category',
        Column(children: [
          SizedBox(
            height: 180,
            child: CustomPaint(
              painter: DonutPainter(totals, Theme.of(context).dividerColor),
              child: Center(child: Text(money(total), style: const TextStyle(fontWeight: FontWeight.bold))),
            ),
          ),
          const Text('Tap a category to see every record'),
          for (var i = 0; i < cats.length; i++)
            if (by[i].isNotEmpty)
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                leading: CircleAvatar(
                  backgroundColor: cats[i].color.withAlpha(50),
                  child: Icon(cats[i].icon, color: cats[i].color, size: 20),
                ),
                title: Text(cats[i].name),
                subtitle: Text('${by[i].length} records, ${(totals[i] / total * 100).round()}%'),
                trailing: Text(money(totals[i]), style: const TextStyle(fontWeight: FontWeight.bold)),
                children: [
                  for (final e in (by[i]..sort((a, b) => b.date.compareTo(a.date))))
                    ListTile(
                      dense: true,
                      title: Text(e.note.isEmpty ? cats[i].name : e.note),
                      subtitle: Text(dayLabel(e.date)),
                      trailing: Text(money(e.amount)),
                    ),
                ],
              ),
        ]),
      ),
      card(
        'Category comparison',
        Column(children: [
          for (var i = 0; i < cats.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(children: [
                SizedBox(width: 80, child: Text(cats[i].name)),
                Expanded(
                  child: LinearProgressIndicator(
                    value: totals[i] / mx, minHeight: 10,
                    borderRadius: BorderRadius.circular(5), color: cats[i].color,
                  ),
                ),
              ]),
            ),
        ]),
      ),
      card(
        'Last 14 days (running total)',
        SizedBox(height: 120, width: double.infinity, child: CustomPaint(painter: LinePainter(pts))),
      ),
    ]);
  }
}

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});
  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(16), children: [
        card(
          'Settings',
          Column(children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Dark mode'),
              value: store.dark,
              onChanged: store.setDark,
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Currency'),
              trailing: DropdownButton<String>(
                value: store.currency,
                items: [
                  for (final c in currencies.keys)
                    DropdownMenuItem(value: c, child: Text('${currencies[c]} $c')),
                ],
                onChanged: (v) { if (v != null) store.setCurrency(v); },
              ),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Use a monthly budget'),
              value: store.budget != null,
              onChanged: (v) => store.setBudget(v ? (store.budget ?? 1000) : null),
            ),
            if (store.budget != null)
              TextFormField(
                initialValue: store.budget!.toStringAsFixed(0),
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Monthly budget', border: OutlineInputBorder()),
                onChanged: (v) {
                  final x = double.tryParse(v.replaceAll(',', ''));
                  if (x != null && x > 0) store.setBudget(x);
                },
              ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Fingerprint unlock'),
              value: store.bio,
              onChanged: (v) async {
                if (!v || await bioOk()) store.setBio(v);
              },
            ),
          ]),
        ),
        card(
          'Account',
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Signed in as ${store.email ?? ''}'),
            const SizedBox(height: 12),
            OutlinedButton(onPressed: store.lock, child: const Text('Lock app now')),
            const SizedBox(height: 8),
            OutlinedButton(onPressed: store.logout, child: const Text('Log out')),
          ]),
        ),
      ]);
}
