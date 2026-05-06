import 'package:flutter/material.dart';

class ModeloNodo {
  String mensaje;
  double x, y, radio;
  Color color;
  ModeloNodo(this.mensaje, this.x, this.y, this.radio, this.color);
}

class ModeloArco {
  int nodoOrigen;
  int nodoDestino;
  double peso;
  double curvatura;
  ModeloArco(
    this.nodoOrigen,
    this.nodoDestino,
    this.peso, {
    this.curvatura = 0.0,
  });
}
