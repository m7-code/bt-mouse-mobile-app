import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

const ch = MethodChannel('bt_mouse');

void main() => runApp(const MaterialApp(home: MousePage()));

class MousePage extends StatefulWidget {
  const MousePage({super.key});
  @override
  State<MousePage> createState() => _MousePageState();
}

class _MousePageState extends State<MousePage> {
  List<Map<String, String>> devices = [];
  String status = 'Setup dabao';
  String lastSend = 'send: -';

  Future<void> setup() async {
    final ok = await ch.invokeMethod<bool>('init') ?? false;
    if (!ok) {
      setState(() => status = 'Permission allow karo, phir dobara dabao');
      return;
    }
    await Future.delayed(const Duration(seconds: 1));
    final list = await ch.invokeMethod<List>('bonded') ?? [];
    setState(() {
      devices = list.map((e) => Map<String, String>.from(e as Map)).toList();
      status = 'PC chuno';
    });
  }

  Future<void> connect(String address) async {
    await ch.invokeMethod('connect', {'address': address});
    await Future.delayed(const Duration(seconds: 2));
    final c = await ch.invokeMethod<bool>('status') ?? false;
    setState(() => status = c ? 'Connected' : 'Connect nahi hua');
  }

  Future<void> move(int dx, int dy) async {
    final ok = await ch.invokeMethod<bool>('move', {'dx': dx, 'dy': dy}) ?? false;
    final s = ok ? 'send: OK' : 'send: FAIL';
    if (mounted && s != lastSend) setState(() => lastSend = s);
  }

  Future<void> testMove() async {
    for (var i = 0; i < 20; i++) {
      await move(10, 0);
      await Future.delayed(const Duration(milliseconds: 20));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('BT Mouse: $status\n$lastSend',
            style: const TextStyle(fontSize: 16)),
      ),
      body: SafeArea(
        child: Column(children: [
          Wrap(spacing: 8, children: [
            ElevatedButton(onPressed: setup, child: const Text('Setup')),
            ElevatedButton(onPressed: testMove, child: const Text('Test')),
            for (final d in devices)
              ElevatedButton(
                  onPressed: () => connect(d['address']!),
                  child: Text(d['name']!)),
          ]),
          Expanded(
            child: GestureDetector(
              onPanUpdate: (d) =>
                  move((d.delta.dx * 2).round(), (d.delta.dy * 2).round()),
              onTap: () => ch.invokeMethod('click', {'button': 1}),
              child: Container(
                margin: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                    color: Colors.grey.shade200,
                    borderRadius: BorderRadius.circular(16)),
                child: const Center(child: Text('Touchpad')),
              ),
            ),
          ),
          Row(children: [
            Expanded(
                child: TextButton(
                    onPressed: () => ch.invokeMethod('click', {'button': 1}),
                    child: const Text('Left'))),
            Expanded(
                child: TextButton(
                    onPressed: () => ch.invokeMethod('click', {'button': 2}),
                    child: const Text('Right'))),
          ]),
        ]),
      ),
    );
  }
}