import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => CartProvider()),
      ],
      child: MaterialApp(
        title: 'RJ GROCERY',
        theme: ThemeData(primarySwatch: Colors.teal),
        home: const LaunchScreen(),
      ),
    );
  }
}

// Simple AuthProvider using SharedPreferences (NOT secure, demo only)
class AuthProvider extends ChangeNotifier {
  String? _user;
  String? get user => _user;

  Future<void> loadUser() async {
    final prefs = await SharedPreferences.getInstance();
    _user = prefs.getString('rj_user');
    notifyListeners();
  }

  Future<bool> login(String phone, String password) async {
    final prefs = await SharedPreferences.getInstance();
    final key = 'rj_user_data_$phone';
    if (prefs.containsKey(key)) {
      final raw = prefs.getString(key)!;
      final map = jsonDecode(raw);
      if (map['password'] == password) {
        _user = phone;
        prefs.setString('rj_user', phone);
        notifyListeners();
        return true;
      }
      return false;
    }
    return false;
  }

  Future<bool> register(String phone, String password, String name) async {
    final prefs = await SharedPreferences.getInstance();
    final key = 'rj_user_data_$phone';
    if (prefs.containsKey(key)) return false; // already
    final map = {'name': name, 'password': password};
    prefs.setString(key, jsonEncode(map));
    _user = phone;
    prefs.setString('rj_user', phone);
    notifyListeners();
    return true;
  }

  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('rj_user');
    _user = null;
    notifyListeners();
  }
}

class Product {
  final String id;
  final String name;
  final String desc;
  final double price;
  final String image;

  Product({required this.id, required this.name, required this.desc, required this.price, required this.image});
}

class CartProvider extends ChangeNotifier {
  final Map<String, int> _items = {};

  Map<String, int> get items => _items;

  void add(Product p) {
    _items.update(p.id, (v) => v + 1, ifAbsent: () => 1);
    notifyListeners();
  }

  void remove(Product p) {
    if (!_items.containsKey(p.id)) return;
    final cur = _items[p.id]!;
    if (cur <= 1) _items.remove(p.id);
    else _items[p.id] = cur - 1;
    notifyListeners();
  }

  int count() => _items.values.fold(0, (a, b) => a + b);

  double total(List<Product> catalog) {
    double sum = 0;
    _items.forEach((id, qty) {
      final p = catalog.firstWhere((e) => e.id == id);
      sum += p.price * qty;
    });
    return sum;
  }

  void clear() {
    _items.clear();
    notifyListeners();
  }
}

// Sample catalog
final List<Product> sampleProducts = List.generate(
  8,
  (i) => Product(
    id: 'p\$i',
    name: ['Rice 5kg', 'Wheat 5kg', 'Milk 1L', 'Tea 250g', 'Sugar 1kg', 'Oil 1L', 'Salt 1kg', 'Biscuits'][i % 8],
    desc: 'Fresh and high quality',
    price: [240, 200, 50, 120, 45, 180, 20, 35][i % 8].toDouble(),
    image: '',
  ),
);

class LaunchScreen extends StatefulWidget {
  const LaunchScreen({super.key});

  @override
  State<LaunchScreen> createState() => _LaunchScreenState();
}

class _LaunchScreenState extends State<LaunchScreen> {
  bool _init = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_init) {
      final auth = Provider.of<AuthProvider>(context, listen: false);
      auth.loadUser();
      _init = true;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<AuthProvider>(builder: (context, auth, _) {
      if (auth.user == null) return const AuthHome();
      return const HomePage();
    });
  }
}

class AuthHome extends StatelessWidget {
  const AuthHome({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('RJ GROCERY')),
      body: Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ElevatedButton(
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LoginPage())),
            child: const Text('Login'),
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const RegisterPage())),
            child: const Text('Register'),
          ),
        ]),
      ),
    );
  }
}

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final phoneCtrl = TextEditingController();
  final passCtrl = TextEditingController();
  bool loading = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Login')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(children: [
          TextField(controller: phoneCtrl, decoration: const InputDecoration(labelText: 'Phone')),
          TextField(controller: passCtrl, decoration: const InputDecoration(labelText: 'Password'), obscureText: true),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: loading
                ? null
                : () async {
                    setState(() => loading = true);
                    final ok = await Provider.of<AuthProvider>(context, listen: false).login(phoneCtrl.text.trim(), passCtrl.text);
                    setState(() => loading = false);
                    if (ok) Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => const HomePage()), (r) => false);
                    else ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Invalid credentials')));
                  },
            child: loading ? const CircularProgressIndicator.adaptive() : const Text('Login'),
          )
        ]),
      ),
    );
  }
}

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final phoneCtrl = TextEditingController();
  final nameCtrl = TextEditingController();
  final passCtrl = TextEditingController();
  bool loading = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Register')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(children: [
          TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Name')),
          TextField(controller: phoneCtrl, decoration: const InputDecoration(labelText: 'Phone')),
          TextField(controller: passCtrl, decoration: const InputDecoration(labelText: 'Password'), obscureText: true),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: loading
                ? null
                : () async {
                    setState(() => loading = true);
                    final ok = await Provider.of<AuthProvider>(context, listen: false).register(phoneCtrl.text.trim(), passCtrl.text, nameCtrl.text.trim());
                    setState(() => loading = false);
                    if (ok) Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => const HomePage()), (r) => false);
                    else ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('User exists')));
                  },
            child: loading ? const CircularProgressIndicator.adaptive() : const Text('Register'),
          )
        ]),
      ),
    );
  }
}

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final cart = Provider.of<CartProvider>(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('RJ GROCERY'),
        actions: [
          IconButton(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CartPage())), icon: const Icon(Icons.shopping_cart)),
          PopupMenuButton<String>(onSelected: (v) {
            if (v == 'logout') Provider.of<AuthProvider>(context, listen: false).logout();
          }, itemBuilder: (_) => [const PopupMenuItem(value: 'logout', child: Text('Logout'))])
        ],
      ),
      body: ListView.builder(
        itemCount: sampleProducts.length,
        itemBuilder: (context, i) {
          final p = sampleProducts[i];
          return ListTile(
            leading: const CircleAvatar(child: Icon(Icons.local_grocery_store)),
            title: Text(p.name),
            subtitle: Text('\${p.desc} - ₹\${p.price.toStringAsFixed(0)}'),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              IconButton(onPressed: () => cart.remove(p), icon: const Icon(Icons.remove)),
              Text('\${cart.items[p.id] ?? 0}'),
              IconButton(onPressed: () => cart.add(p), icon: const Icon(Icons.add)),
            ]),
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CartPage())),
        label: Consumer<CartProvider>(builder: (_, c, __) => Text('Cart (\${c.count()})')),
        icon: const Icon(Icons.shopping_bag),
      ),
    );
  }
}

class CartPage extends StatelessWidget {
  const CartPage({super.key});

  @override
  Widget build(BuildContext context) {
    final cart = Provider.of<CartProvider>(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Your Cart')),
      body: Column(children: [
        Expanded(
            child: ListView(
          children: cart.items.entries.map((e) {
            final p = sampleProducts.firstWhere((x) => x.id == e.key);
            return ListTile(
              title: Text(p.name),
              subtitle: Text('Qty: \${e.value}  •  ₹\${(p.price * e.value).toStringAsFixed(0)}'),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton(onPressed: () => cart.remove(p), icon: const Icon(Icons.remove)),
                IconButton(onPressed: () => cart.add(p), icon: const Icon(Icons.add)),
              ]),
            );
          }).toList(),
        )),
        Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(children: [
            Text('Total: ₹\${cart.total(sampleProducts).toStringAsFixed(0)}', style: const TextStyle(fontSize: 18)),
            const SizedBox(height: 8),
            ElevatedButton(
                onPressed: cart.items.isEmpty
                    ? null
                    : () async {
                        final totalAmt = cart.total(sampleProducts).toStringAsFixed(0);
                        // Simple UPI url. Replace pa with your VPA or let user enter at runtime.
                        final upiUrl = Uri.parse('upi://pay?pa=merchant@upi&pn=RJ%20GROCERY&tn=Order&am=\$totalAmt&cu=INR');
                        if (await canLaunchUrl(upiUrl)) {
                          await launchUrl(upiUrl);
                        } else {
                          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No UPI app found')));
                        }
                      },
                child: const Text('Pay via UPI')),
            const SizedBox(height: 8),
            OutlinedButton(
                onPressed: () {
                  // Fake place order flow
                  cart.clear();
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Order placed (demo)')));
                },
                child: const Text('Place Order (Cash on Delivery)'))
          ]),
        )
      ]),
    );
  }
}
