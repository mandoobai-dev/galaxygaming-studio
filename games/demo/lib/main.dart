import 'package:flutter/material.dart';

void main() => runApp(const MaterialApp(home: PlayPage()));

class PlayPage extends StatefulWidget {
  const PlayPage({super.key});
  @override
  State<PlayPage> createState() => _PlayPageState();
}

class _PlayPageState extends State<PlayPage> {
  int score = 0;

  void tap() => setState(() => score++);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('لعبة تجريبية')),
      body: Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('$score', style: const TextStyle(fontSize: 64)),
          const SizedBox(height: 24),
          FilledButton(onPressed: tap, child: const Text('العب')),
        ]),
      ),
    );
  }
}
