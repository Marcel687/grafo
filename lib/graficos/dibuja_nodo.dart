import 'package:flutter/material.dart';
import 'package:grafo/modelo_nodo.dart';
import 'dart:math';
import 'dart:ui' as ui;

class DibujaNodo extends CustomPainter {
  final List<ModeloNodo> vNodo;
  final List<ModeloArco> vArco;
  final double t; // 0.0 → 1.0 animación de la pelota
  final List<int> rutaOptima;
  final double distanciaOptima;
  final bool animandoRuta;
  final bool rutaCompleta; // true cuando la animación terminó
  final int nodoPartida;
  final int primerNodoSeleccionado; // para resaltar el primer nodo al crear arco

  static const Color _colorArco = Color(0xFF90A4AE);
  static const Color _colorNodo = Color(0xFF5C6BC0);
  static const Color _colorNodoPartida = Color(0xFF26A69A);
  static const Color _colorRuta = Color(0xFFEF5350);
  static const Color _colorPelota = Color(0xFFFFCA28);
  static const Color _colorBordePelota = Color(0xFFFF8F00);
  static const Color _colorTexto = Colors.white;

  DibujaNodo(
    this.vNodo, [
    this.vArco = const [],
    this.t = 0.0,
    this.rutaOptima = const [],
    this.distanciaOptima = 0.0,
    this.animandoRuta = false,
    this.rutaCompleta = false,
    this.nodoPartida = -1,
    this.primerNodoSeleccionado = -1,
  ]);

  Offset _calcularPuntoControl(Offset p1, Offset p2, double curvatura) {
    final dx = p2.dx - p1.dx;
    final dy = p2.dy - p1.dy;
    final distancia = sqrt(dx * dx + dy * dy);
    if (distancia == 0) return Offset((p1.dx + p2.dx) / 2, (p1.dy + p2.dy) / 2);
    final perpX = -dy / distancia;
    final perpY = dx / distancia;
    final midX = (p1.dx + p2.dx) / 2;
    final midY = (p1.dy + p2.dy) / 2;
    final desviacion = (distancia / 2) * curvatura;
    return Offset(midX + perpX * desviacion, midY + perpY * desviacion);
  }

  Offset _puntoEnBezier(Offset p0, Offset control, Offset p2, double tParam) {
    final mt = 1.0 - tParam;
    return Offset(
      mt * mt * p0.dx + 2 * mt * tParam * control.dx + tParam * tParam * p2.dx,
      mt * mt * p0.dy + 2 * mt * tParam * control.dy + tParam * tParam * p2.dy,
    );
  }

  ModeloArco? _buscarArista(int nodoActual, int nodoSiguiente) {
    for (var arco in vArco) {
      if ((arco.nodoOrigen == nodoActual && arco.nodoDestino == nodoSiguiente) ||
          (arco.nodoOrigen == nodoSiguiente && arco.nodoDestino == nodoActual)) {
        return arco;
      }
    }
    return null;
  }

  String _formatearPeso(double peso) {
    if (peso == peso.roundToDouble()) return peso.toInt().toString();
    return peso.toStringAsFixed(1);
  }

  List<_Segmento> _construirSegmentos() {
    List<_Segmento> segmentos = [];
    for (int i = 0; i < rutaOptima.length - 1; i++) {
      int idxActual = rutaOptima[i];
      int idxSiguiente = rutaOptima[i + 1];
      if (idxActual < 0 || idxActual >= vNodo.length ||
          idxSiguiente < 0 || idxSiguiente >= vNodo.length) continue;

      final p0 = Offset(vNodo[idxActual].x, vNodo[idxActual].y);
      final p2 = Offset(vNodo[idxSiguiente].x, vNodo[idxSiguiente].y);
      ModeloArco? arco = _buscarArista(idxActual, idxSiguiente);
      double curvatura = arco?.curvatura ?? 0.0;

      bool esInverso = arco != null &&
          arco.nodoOrigen == idxSiguiente &&
          arco.nodoDestino == idxActual;

      Offset control;
      if (curvatura == 0) {
        control = Offset((p0.dx + p2.dx) / 2, (p0.dy + p2.dy) / 2);
      } else {
        Offset pOrigen = esInverso ? p2 : p0;
        Offset pDestino = esInverso ? p0 : p2;
        control = _calcularPuntoControl(pOrigen, pDestino, curvatura);
      }
      segmentos.add(_Segmento(p0, control, p2, curvatura != 0));
    }
    return segmentos;
  }

  @override
  void paint(Canvas canvas, Size size) {
    // ─── Fondo degradado sutil ────────────────────────────────────────────
    // (ya lo maneja el Scaffold, aquí solo pintamos los elementos del grafo)

    // ─── Dibujar aristas del grafo ────────────────────────────────────────
    final Paint arcoPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..color = _colorArco;

    final Paint arcoSombraPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..color = Colors.black.withAlpha(40);

    for (var arco in vArco) {
      if (arco.nodoOrigen < 0 || arco.nodoOrigen >= vNodo.length ||
          arco.nodoDestino < 0 || arco.nodoDestino >= vNodo.length) continue;

      var nodoO = vNodo[arco.nodoOrigen];
      var nodoD = vNodo[arco.nodoDestino];
      final p1 = Offset(nodoO.x, nodoO.y);
      final p2 = Offset(nodoD.x, nodoD.y);

      if (arco.curvatura == 0) {
        canvas.drawLine(p1, p2, arcoSombraPaint);
        canvas.drawLine(p1, p2, arcoPaint);
      } else {
        final ctrl = _calcularPuntoControl(p1, p2, arco.curvatura);
        final path = Path()
          ..moveTo(p1.dx, p1.dy)
          ..quadraticBezierTo(ctrl.dx, ctrl.dy, p2.dx, p2.dy);
        canvas.drawPath(path, arcoSombraPaint);
        canvas.drawPath(path, arcoPaint);
      }

      // Etiqueta del peso
      _dibujarEtiquetaPeso(canvas, arco, nodoO, nodoD);
    }

    // ─── Dibujar ruta óptima ──────────────────────────────────────────────
    if (rutaOptima.length >= 2) {
      List<_Segmento> segmentos = _construirSegmentos();
      int totalSegmentos = segmentos.length;

      if (totalSegmentos > 0) {
        // Cuántos segmentos pintar depende de si estamos animando, terminamos, o mostramos completo
        int segmentosAMostrar;
        double tSegmentoActual = 0;

        if (rutaCompleta || (!animandoRuta && rutaOptima.isNotEmpty)) {
          // Mostrar TODA la ruta completa (animación terminó o ya se calculó)
          segmentosAMostrar = totalSegmentos;
          tSegmentoActual = 1.0;
        } else {
          double progresoTotal = t * totalSegmentos;
          segmentosAMostrar = progresoTotal.floor().clamp(0, totalSegmentos);
          tSegmentoActual = progresoTotal - segmentosAMostrar;
        }

        // Sombra de la ruta
        Paint rutaSombraPaint = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 8
          ..color = _colorRuta.withAlpha(60);

        // Ruta principal con gradiente visual
        Paint rutaPaint = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4.5
          ..color = _colorRuta
          ..strokeCap = StrokeCap.round;

        // Dibujar segmentos completos
        for (int i = 0; i < segmentosAMostrar; i++) {
          _dibujarSegmento(canvas, segmentos[i], rutaSombraPaint);
          _dibujarSegmento(canvas, segmentos[i], rutaPaint);
          // Flecha al final de cada segmento completo
          _dibujarFlecha(canvas, segmentos[i], 1.0, rutaPaint);
        }

        // Dibujar segmento parcial (solo durante la animación)
        if (animandoRuta && segmentosAMostrar < totalSegmentos && tSegmentoActual > 0) {
          _dibujarSegmentoParcial(
              canvas, segmentos[segmentosAMostrar], tSegmentoActual, rutaSombraPaint);
          _dibujarSegmentoParcial(
              canvas, segmentos[segmentosAMostrar], tSegmentoActual, rutaPaint);
        }

        // ─── Pelota (solo durante la animación) ──────────────────────────
        if (animandoRuta && t > 0 && t < 1.0) {
          double progresoTotal = t * totalSegmentos;
          int segActual = progresoTotal.floor().clamp(0, totalSegmentos - 1);
          double tSeg = progresoTotal - segActual;

          _Segmento seg = segmentos[segActual];
          Offset posicion;
          if (seg.esCurva) {
            posicion = _puntoEnBezier(seg.p0, seg.control, seg.p2, tSeg);
          } else {
            posicion = Offset(
              seg.p0.dx + (seg.p2.dx - seg.p0.dx) * tSeg,
              seg.p0.dy + (seg.p2.dy - seg.p0.dy) * tSeg,
            );
          }

          // Halo de la pelota
          canvas.drawCircle(
            posicion,
            16,
            Paint()..color = _colorPelota.withAlpha(60),
          );
          // Pelota con gradiente
          final pelotaGrad = Paint()
            ..shader = ui.Gradient.radial(
              Offset(posicion.dx - 3, posicion.dy - 3),
              12,
              [Colors.amberAccent, _colorPelota, _colorBordePelota],
              [0.0, 0.6, 1.0],
            );
          canvas.drawCircle(posicion, 12, pelotaGrad);
          canvas.drawCircle(
            posicion,
            12,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2
              ..color = _colorBordePelota,
          );
        }

        // Números de orden sobre los nodos de la ruta
        if (rutaCompleta || (!animandoRuta && rutaOptima.isNotEmpty)) {
          _dibujarOrdenRuta(canvas);
        }
      }
    }

    // ─── Dibujar nodos ────────────────────────────────────────────────────
    for (int i = 0; i < vNodo.length; i++) {
      _dibujarNodo(canvas, i);
    }
  }

  void _dibujarEtiquetaPeso(Canvas canvas, ModeloArco arco, ModeloNodo nodoO, ModeloNodo nodoD) {
    final pesoFormateado = _formatearPeso(arco.peso);
    final dx = nodoD.x - nodoO.x;
    final dy = nodoD.y - nodoO.y;
    final distancia = sqrt(dx * dx + dy * dy);
    if (distancia == 0) return;

    Offset posicionPeso;
    if (arco.curvatura == 0) {
      posicionPeso = Offset((nodoO.x + nodoD.x) / 2, (nodoO.y + nodoD.y) / 2);
    } else {
      final perpX = -dy / distancia;
      final perpY = dx / distancia;
      final midX = (nodoO.x + nodoD.x) / 2;
      final midY = (nodoO.y + nodoD.y) / 2;
      final desv = (distancia / 2) * arco.curvatura;
      final cx = midX + perpX * desv;
      final cy = midY + perpY * desv;
      posicionPeso = Offset(
        0.25 * nodoO.x + 0.5 * cx + 0.25 * nodoD.x,
        0.25 * nodoO.y + 0.5 * cy + 0.25 * nodoD.y,
      );
    }

    final textPainter = TextPainter(
      text: TextSpan(
        text: pesoFormateado,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 13,
          fontWeight: FontWeight.bold,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    const padding = 5.0;
    final bgPaint = Paint()
      ..color = const Color(0xFF37474F)
      ..style = PaintingStyle.fill;

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          posicionPeso.dx - textPainter.width / 2 - padding,
          posicionPeso.dy - textPainter.height / 2 - padding,
          textPainter.width + padding * 2,
          textPainter.height + padding * 2,
        ),
        const Radius.circular(5),
      ),
      bgPaint,
    );
    textPainter.paint(
      canvas,
      Offset(posicionPeso.dx - textPainter.width / 2,
          posicionPeso.dy - textPainter.height / 2),
    );
  }

  void _dibujarNodo(Canvas canvas, int i) {
    var ele = vNodo[i];
    bool esPartida = (i == nodoPartida);
    bool esPrimerSeleccionado = (i == primerNodoSeleccionado);

    // Sombra
    canvas.drawCircle(
      Offset(ele.x + 3, ele.y + 4),
      ele.radio,
      Paint()..color = Colors.black.withAlpha(60),
    );

    // Halo si es nodo de partida
    if (esPartida && rutaOptima.isNotEmpty) {
      canvas.drawCircle(
        Offset(ele.x, ele.y),
        ele.radio + 6,
        Paint()..color = _colorNodoPartida.withAlpha(80),
      );
    }

    // Halo si es primer nodo seleccionado para arco
    if (esPrimerSeleccionado) {
      canvas.drawCircle(
        Offset(ele.x, ele.y),
        ele.radio + 6,
        Paint()
          ..color = Colors.amberAccent.withAlpha(120)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
    }

    // Círculo principal con gradiente
    Color colorBase = esPartida && rutaOptima.isNotEmpty ? _colorNodoPartida : _colorNodo;
    final grad = Paint()
      ..shader = ui.Gradient.radial(
        Offset(ele.x - ele.radio * 0.3, ele.y - ele.radio * 0.3),
        ele.radio * 1.2,
        [colorBase.withAlpha(230), colorBase, Color.alphaBlend(Colors.black45, colorBase)],
        [0.0, 0.5, 1.0],
      );
    canvas.drawCircle(Offset(ele.x, ele.y), ele.radio, grad);

    // Borde
    canvas.drawCircle(
      Offset(ele.x, ele.y),
      ele.radio,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = Colors.white.withAlpha(100),
    );

    // Etiqueta
    final textPainter = TextPainter(
      text: TextSpan(
        text: ele.mensaje,
        style: const TextStyle(
          color: _colorTexto,
          fontSize: 16,
          fontWeight: FontWeight.bold,
          shadows: [Shadow(color: Colors.black54, blurRadius: 3)],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    textPainter.paint(
      canvas,
      Offset(ele.x - textPainter.width / 2, ele.y - textPainter.height / 2),
    );
  }

  void _dibujarOrdenRuta(Canvas canvas) {
    // Mostrar numeritos de orden (1°, 2°, 3°...) sobre cada nodo visitado
    for (int i = 0; i < rutaOptima.length - 1; i++) {
      int idx = rutaOptima[i];
      if (idx < 0 || idx >= vNodo.length) continue;
      var nodo = vNodo[idx];
      String orden = '${i + 1}';
      final textPainter = TextPainter(
        text: TextSpan(
          text: orden,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 11,
            fontWeight: FontWeight.bold,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      final badgePaint = Paint()
        ..color = _colorRuta
        ..style = PaintingStyle.fill;
      double bx = nodo.x + nodo.radio * 0.65;
      double by = nodo.y - nodo.radio * 0.65;
      canvas.drawCircle(Offset(bx, by), 10, badgePaint);
      textPainter.paint(
          canvas, Offset(bx - textPainter.width / 2, by - textPainter.height / 2));
    }
  }

  void _dibujarFlecha(Canvas canvas, _Segmento seg, double tPos, Paint paint) {
    // Dibuja una pequeña flecha en el punto tPos del segmento
    Offset pos, posAnterior;
    const double delta = 0.05;
    double tAnterior = (tPos - delta).clamp(0.0, 1.0);

    if (seg.esCurva) {
      pos = _puntoEnBezier(seg.p0, seg.control, seg.p2, tPos);
      posAnterior = _puntoEnBezier(seg.p0, seg.control, seg.p2, tAnterior);
    } else {
      pos = Offset(
        seg.p0.dx + (seg.p2.dx - seg.p0.dx) * tPos,
        seg.p0.dy + (seg.p2.dy - seg.p0.dy) * tPos,
      );
      posAnterior = Offset(
        seg.p0.dx + (seg.p2.dx - seg.p0.dx) * tAnterior,
        seg.p0.dy + (seg.p2.dy - seg.p0.dy) * tAnterior,
      );
    }

    final dx = pos.dx - posAnterior.dx;
    final dy = pos.dy - posAnterior.dy;
    final len = sqrt(dx * dx + dy * dy);
    if (len == 0) return;

    final ux = dx / len;
    final uy = dy / len;
    const arrowSize = 10.0;

    final Path flecha = Path()
      ..moveTo(pos.dx, pos.dy)
      ..lineTo(
          pos.dx - arrowSize * ux + arrowSize * 0.5 * (-uy),
          pos.dy - arrowSize * uy + arrowSize * 0.5 * ux)
      ..lineTo(
          pos.dx - arrowSize * ux - arrowSize * 0.5 * (-uy),
          pos.dy - arrowSize * uy - arrowSize * 0.5 * ux)
      ..close();

    canvas.drawPath(
        flecha,
        Paint()
          ..color = _colorRuta
          ..style = PaintingStyle.fill);
  }

  void _dibujarSegmento(Canvas canvas, _Segmento seg, Paint paint) {
    if (!seg.esCurva) {
      canvas.drawLine(seg.p0, seg.p2, paint);
    } else {
      final path = Path()
        ..moveTo(seg.p0.dx, seg.p0.dy)
        ..quadraticBezierTo(seg.control.dx, seg.control.dy, seg.p2.dx, seg.p2.dy);
      canvas.drawPath(path, paint);
    }
  }

  void _dibujarSegmentoParcial(
      Canvas canvas, _Segmento seg, double tFraccion, Paint paint) {
    if (tFraccion <= 0) return;
    if (tFraccion >= 1) {
      _dibujarSegmento(canvas, seg, paint);
      return;
    }
    if (!seg.esCurva) {
      final pFin = Offset(
        seg.p0.dx + (seg.p2.dx - seg.p0.dx) * tFraccion,
        seg.p0.dy + (seg.p2.dy - seg.p0.dy) * tFraccion,
      );
      canvas.drawLine(seg.p0, pFin, paint);
    } else {
      final p01 = Offset(
        seg.p0.dx + (seg.control.dx - seg.p0.dx) * tFraccion,
        seg.p0.dy + (seg.control.dy - seg.p0.dy) * tFraccion,
      );
      final p12 = Offset(
        seg.control.dx + (seg.p2.dx - seg.control.dx) * tFraccion,
        seg.control.dy + (seg.p2.dy - seg.control.dy) * tFraccion,
      );
      final pMid = Offset(
        p01.dx + (p12.dx - p01.dx) * tFraccion,
        p01.dy + (p12.dy - p01.dy) * tFraccion,
      );
      final path = Path()
        ..moveTo(seg.p0.dx, seg.p0.dy)
        ..quadraticBezierTo(p01.dx, p01.dy, pMid.dx, pMid.dy);
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant DibujaNodo old) =>
      old.t != t ||
      old.vNodo != vNodo ||
      old.vArco != vArco ||
      old.rutaOptima != rutaOptima ||
      old.rutaCompleta != rutaCompleta ||
      old.animandoRuta != animandoRuta ||
      old.primerNodoSeleccionado != primerNodoSeleccionado;
}

class _Segmento {
  final Offset p0;
  final Offset control;
  final Offset p2;
  final bool esCurva;
  _Segmento(this.p0, this.control, this.p2, this.esCurva);
}
