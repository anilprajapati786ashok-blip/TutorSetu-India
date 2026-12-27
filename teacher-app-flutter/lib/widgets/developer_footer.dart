import 'package:flutter/material.dart';

class DeveloperFooter extends StatelessWidget {
  final EdgeInsetsGeometry padding;

  const DeveloperFooter({
    super.key,
    this.padding = const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Text(
        'Developed by Anil Prajapati • anilprajapati786ashok@gmail.com • 7307173589',
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 10.5,
          color: Theme.of(context).textTheme.bodySmall?.color?.withValues(alpha: 0.65) ?? Colors.grey,
        ),
      ),
    );
  }
}
