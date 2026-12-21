import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

const ch = MethodChannel('bt_mouse');

void main() => runApp(const BtMouseApp());

class BtMouseApp extends StatelessWidget {
  const BtMouseApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'BT Mouse',
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFF3F51B5),
        scaffoldBackgroundColor: const Color(0xFFF2F3F7),
      ),
      home: const MousePage(),
    );
  }
}

class MousePage extends StatefulWidget {
  const MousePage({super.key});
  @override
  State<MousePage> createState() => _MousePageState();
}

class _MousePageState extends State<MousePage> {
  List<Map<String, String>> devices = [];
  String? selectedAddress;
  String? connectedName;
  bool connected = false;
  bool busy = false;
  double sensitivity = 2.0;
  bool panelOpen = true;
  String message = 'Tap Setup to get started';

  Future<void> setup() async {
    setState(() {
      busy = true;
      message = 'Setting up Bluetooth...';
    });
    final ok = await ch.invokeMethod<bool>('init') ?? false;
    if (!ok) {
      setState(() {
        busy = false;
        message = 'Bluetooth permission needed. Allow it, then tap Setup again.';
      });
      return;
    }
    await Future.delayed(const Duration(seconds: 1));
    final list = await ch.invokeMethod<List>('bonded') ?? [];
    final c = await ch.invokeMethod<bool>('status') ?? false;
    final parsed =
        list.map((e) => Map<String, String>.from(e as Map)).toList();
    setState(() {
      devices = parsed;
      connected = c;
      busy = false;
      if (parsed.isEmpty) {
        message = 'No paired devices found. Pair your PC in Bluetooth settings first.';
      } else if (c) {
        message = connectedName != null ? 'Connected to $connectedName' : 'Connected';
      } else {
        message = 'Select your PC below';
      }
    });
  }

  Future<void> connect(Map<String, String> d) async {
    setState(() {
      busy = true;
      selectedAddress = d['address'];
      message = 'Connecting to ${d['name']}...';
    });
    await ch.invokeMethod('connect', {'address': d['address']});
    await Future.delayed(const Duration(seconds: 2));
    final c = await ch.invokeMethod<bool>('status') ?? false;
    setState(() {
      busy = false;
      connected = c;
      connectedName = c ? d['name'] : null;
      if (c) panelOpen = false;
      message = c
          ? 'Connected to ${d['name']}'
          : 'Could not connect. Make sure the PC Bluetooth is on and try again.';
    });
  }

  Future<void> move(int dx, int dy, [int wheel = 0]) async {
    final ok = await ch.invokeMethod<bool>(
            'move', {'dx': dx, 'dy': dy, 'wheel': wheel}) ??
        false;
    if (ok != connected && mounted) {
      setState(() {
        connected = ok;
        message = ok
            ? (connectedName != null ? 'Connected to $connectedName' : 'Connected')
            : 'Connection lost. Select your PC to reconnect.';
      });
    }
  }

  Future<void> click(int button) async {
    HapticFeedback.lightImpact();
    await ch.invokeMethod('click', {'button': button});
  }

  Future<void> testMove() async {
    for (var i = 0; i < 20; i++) {
      await move(10, 0);
      await Future.delayed(const Duration(milliseconds: 20));
    }
  }

  Widget mouseButton(String label, int button, BorderRadius radius) {
    return Expanded(
      child: Material(
        color: Colors.white,
        elevation: 2,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: Colors.grey.shade400, width: 1.5),
        ),
        child: InkWell(
          onTap: () => click(button),
          child: Center(
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.5,
                color: Colors.grey.shade800,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget scrollWheel() {
    return GestureDetector(
      onVerticalDragUpdate: (d) => move(0, 0, (d.delta.dy / 2).round()),
      child: Container(
        width: 64,
        margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.grey.shade800,
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: Colors.grey.shade500, width: 2),
        ),
        child: const Column(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            Icon(Icons.keyboard_arrow_up, color: Colors.white70),
            Text('SCROLL',
                style: TextStyle(
                    color: Colors.white54, fontSize: 9, letterSpacing: 1)),
            Icon(Icons.keyboard_arrow_down, color: Colors.white70),
          ],
        ),
      ),
    );
  }

  Widget touchpad() {
    return GestureDetector(
      onPanUpdate: (d) => move((d.delta.dx * sensitivity).round(),
          (d.delta.dy * sensitivity).round()),
      onTap: () => click(1),
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.white, Color(0xFFE4E6EE)],
          ),
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(14),
            topRight: Radius.circular(14),
            bottomLeft: Radius.circular(70),
            bottomRight: Radius.circular(70),
          ),
          border: Border.all(color: Colors.grey.shade400, width: 2),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.touch_app_outlined, size: 52, color: Colors.grey.shade400),
            const SizedBox(height: 8),
            Text('Drag to move  •  Tap to click',
                style: TextStyle(color: Colors.grey.shade500, fontSize: 13)),
          ],
        ),
      ),
    );
  }

  Widget connectionPanel() {
    return AnimatedSize(
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeInOut,
      alignment: Alignment.topCenter,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 6, 6, 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.grey.shade300, width: 1.5),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: connected ? Colors.green : Colors.orange,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(message,
                    maxLines: panelOpen ? 2 : 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
              ),
              if (busy)
                const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2)),
              IconButton(
                tooltip: panelOpen ? 'Collapse' : 'Expand',
                icon: Icon(panelOpen
                    ? Icons.keyboard_arrow_down
                    : Icons.keyboard_arrow_up),
                onPressed: () => setState(() => panelOpen = !panelOpen),
              ),
            ]),
            if (panelOpen) ...[
              if (devices.isNotEmpty) ...[
                const SizedBox(height: 4),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 110),
                  child: SingleChildScrollView(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        for (final d in devices)
                          ChoiceChip(
                            avatar: const Icon(Icons.computer, size: 18),
                            label: Text(d['name']!),
                            selected: selectedAddress == d['address'],
                            onSelected: busy ? null : (_) => connect(d),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Row(children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: busy ? null : setup,
                      icon: const Icon(Icons.bluetooth),
                      label: const Text('Setup'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: connected ? testMove : null,
                      icon: const Icon(Icons.north_east),
                      label: const Text('Test'),
                    ),
                  ),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Row(children: [
                  const Icon(Icons.speed, size: 20),
                  Expanded(
                    child: Slider(
                      min: 1,
                      max: 5,
                      divisions: 8,
                      value: sensitivity,
                      label: 'Speed ${sensitivity.toStringAsFixed(1)}x',
                      onChanged: (v) => setState(() => sensitivity = v),
                    ),
                  ),
                ]),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(children: [
            SizedBox(
              height: 110,
              child: Row(children: [
                mouseButton(
                  'LEFT CLICK',
                  1,
                  const BorderRadius.only(
                    topLeft: Radius.circular(50),
                    topRight: Radius.circular(10),
                    bottomLeft: Radius.circular(14),
                    bottomRight: Radius.circular(10),
                  ),
                ),
                scrollWheel(),
                mouseButton(
                  'RIGHT CLICK',
                  2,
                  const BorderRadius.only(
                    topLeft: Radius.circular(10),
                    topRight: Radius.circular(50),
                    bottomLeft: Radius.circular(10),
                    bottomRight: Radius.circular(14),
                  ),
                ),
              ]),
            ),
            const SizedBox(height: 10),
            Expanded(child: touchpad()),
            const SizedBox(height: 12),
            connectionPanel(),
          ]),
        ),
      ),
    );
  }
}