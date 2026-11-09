
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:prueba_jose_andres/widget/button_widget.dart';


class MyHomePage extends StatefulWidget {
  const MyHomePage({super.key});

  @override
  State<MyHomePage> createState() => _MyHomePageState();
}

class _MyHomePageState extends State<MyHomePage> {
  int? number;
  
  String show(){
    return number==null?"":number.toString();
  }
void numberSum(int numberSum){
    print(number);
setState(() {
  number=numberSum+(number??0);
});
}

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor:Colors.blue,
        title: Text("Calculadora"),
      ),
      body:  Column(
        spacing: 20,
          children: [
            Container(
              width: double.infinity,
              height: 100,
              margin: EdgeInsets.all(30),
              decoration: BoxDecoration(
                color: Colors.red,
                borderRadius: BorderRadius.circular(20)
              ),
              alignment: Alignment.center,
              child: Text(show()),
            ),
              Row(
                spacing: 20,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  ButtonCustom(number: "7",onPressed: ()=>numberSum(7)),
                  ButtonCustom(number: "8",onPressed: ()=>numberSum(8)),
                  ButtonCustom(number: "9",onPressed: ()=>numberSum(9)),
                ],
              ),
            Row(
              spacing: 20,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ButtonCustom(number: "4",onPressed: ()=>numberSum(4)),
                ButtonCustom(number: "5",onPressed: ()=>numberSum(5)),
                ButtonCustom(number: "6",onPressed: ()=>numberSum(6)),
              ],
            ),
            Row(
              spacing: 20,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                FloatingActionButton(onPressed: () {},
                  child: Text("1"),
                ),
                FloatingActionButton(onPressed: () {},
                  child: Text("2"),
                ),
                FloatingActionButton(onPressed: () {},
                  child: Text("3"),
                ),
              ],
            ),
         Container(
           height: 500,
           child:    CarouselView(itemExtent: 400, children: [
             Container(color: Colors.blue, child: Text("BLUE"),),
             Container(color: Colors.red, child: Text("Red"),),
             Container(color: Colors.yellow, child: Text("yellow"),)
           ]),
         )
          ],
        ),

    );
  }
}

