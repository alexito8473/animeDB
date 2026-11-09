import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

class ButtonCustom extends StatelessWidget {
  const ButtonCustom({super.key, this.onPressed, required this.number});
  final String number;
  final VoidCallback? onPressed;
  @override
  Widget build(BuildContext context) {
    return FloatingActionButton(onPressed: onPressed,
      backgroundColor: Colors.red,
      shape: Border.all(color: Colors.green,style: BorderStyle.solid),
      elevation: 0,
      child: Text(number),
    );
  }
}
