import 'package:flutter/material.dart';
import '../../theme/kara/kara_colors.dart';

class PlaceholderScreen extends StatelessWidget {
  final String title;
  final String? subtitle;
  final IconData icon;
  const PlaceholderScreen({super.key, required this.title, this.subtitle, this.icon = Icons.construction_rounded});

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    return Scaffold(
      backgroundColor: c.bg,
      appBar: AppBar(title: Text(title), centerTitle: true),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: c.primary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(24),
              ),
              child: Icon(icon, color: c.primary, size: 38),
            ),
            const SizedBox(height: 20),
            Text(title, style: TextStyle(color: c.textPrimary, fontSize: 20, fontWeight: FontWeight.bold, fontFamily: 'Estedad')),
            if (subtitle != null) ...[
              const SizedBox(height: 8),
              Text(subtitle!, style: TextStyle(color: c.textSecondary, fontSize: 13, fontFamily: 'Estedad')),
            ],
          ],
        ),
      ),
    );
  }
}
