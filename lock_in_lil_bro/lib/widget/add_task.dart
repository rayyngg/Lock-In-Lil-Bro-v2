import 'package:flutter/material.dart';

class AddTask extends StatelessWidget {
  const AddTask({super.key, this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        const Text('Add Task'),
        IconButton(
          icon: const Icon(Icons.add),
          iconSize: 30,
          color: Colors.black,
          onPressed: onPressed,
        ),
      ],
    );
  }
}
