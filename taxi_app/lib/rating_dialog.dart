import 'package:flutter/material.dart';

Future<int?> showRatingDialog(BuildContext context, String personName) async {
  int selectedRating = 5;
  return showDialog<int>(
    context: context,
    barrierDismissible: false,
    builder: (context) {
      return StatefulBuilder(
        builder: (context, setState) {
          return AlertDialog(
            title: Text('$personName ni baholang'),
            content: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(5, (index) {
                final starValue = index + 1;
                return IconButton(
                  icon: Icon(
                    starValue <= selectedRating ? Icons.star : Icons.star_border,
                    color: Colors.amber,
                    size: 32,
                  ),
                  onPressed: () {
                    setState(() => selectedRating = starValue);
                  },
                );
              }),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, null),
                child: const Text('O\'tkazib yuborish'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(context, selectedRating),
                child: const Text('Yuborish'),
              ),
            ],
          );
        },
      );
    },
  );
}
