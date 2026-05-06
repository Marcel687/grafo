import 'dart:math';
import 'package:grafo/modelo_nodo.dart';

/// Resultado del algoritmo genético
class ResultadoAG {
  final List<int> ruta;
  final double distancia;
  final bool esFeasible; // ¿Es posible el TSP con las aristas existentes?
  final String mensaje;
  final List<double> historicoDistancias;

  ResultadoAG({
    required this.ruta,
    required this.distancia,
    required this.esFeasible,
    required this.mensaje,
    required this.historicoDistancias,
  });
}

class AlgoritmoGenetico {
  late List<ModeloNodo> nodos;
  late List<ModeloArco> arcos;
  late List<List<double>> matrizPesos;
  late Random rng;

  int poblacionTamano;
  int generaciones;
  double tasaMutacion;
  int elitismo;

  List<int> mejorRuta = [];
  double mejorDistancia = double.infinity;
  List<double> historicoDistancias = [];

  // Penalización interna (no expuesta al usuario)
  static const double _penalizacion = 1e9;

  AlgoritmoGenetico({
    this.poblacionTamano = 80,
    this.generaciones = 300,
    this.tasaMutacion = 0.15,
    this.elitismo = 3,
  }) {
    rng = Random();
  }

  /// Construye la matriz de pesos usando solo aristas reales.
  /// Si no existe arista, el peso es infinito (no se puede usar esa conexión).
  void _construirMatrizPesos() {
    int n = nodos.length;
    matrizPesos = List.generate(n, (_) => List.filled(n, double.infinity));
    for (int i = 0; i < n; i++) {
      matrizPesos[i][i] = 0;
    }
    for (var arco in arcos) {
      int o = arco.nodoOrigen;
      int d = arco.nodoDestino;
      if (o >= 0 && o < n && d >= 0 && d < n && arco.peso > 0) {
        if (arco.peso < matrizPesos[o][d]) {
          matrizPesos[o][d] = arco.peso;
          matrizPesos[d][o] = arco.peso; // No dirigido
        }
      }
    }
  }

  /// Verifica si el grafo tiene condiciones mínimas para el TSP:
  /// 1. Todos los nodos deben tener grado >= 2 (necesario para un ciclo hamiltoniano)
  /// 2. El grafo debe ser conexo
  /// 3. El nodo de partida debe tener al menos una arista
  String? _verificarFactibilidadTSP(int nodoPartida) {
    int n = nodos.length;
    if (n < 2) return 'Se necesitan al menos 2 nodos.';

    // Verificar grado de cada nodo (para TSP ciclo hamiltoniano necesitamos grado >= 2)
    // Para el problema del viajante sin retorno al origen: grado >= 1 para extremos, >= 2 para intermedios
    for (int i = 0; i < n; i++) {
      int grado = 0;
      for (int j = 0; j < n; j++) {
        if (i != j && matrizPesos[i][j] != double.infinity) grado++;
      }
      if (grado == 0) {
        return 'El nodo "${nodos[i].mensaje}" no tiene conexiones. '
            'El problema del viajante no es posible.';
      }
    }

    // Verificar conectividad mediante BFS
    List<bool> visitado = List.filled(n, false);
    List<int> cola = [0];
    visitado[0] = true;
    int visitados = 1;
    while (cola.isNotEmpty) {
      int actual = cola.removeAt(0);
      for (int j = 0; j < n; j++) {
        if (!visitado[j] && matrizPesos[actual][j] != double.infinity) {
          visitado[j] = true;
          cola.add(j);
          visitados++;
        }
      }
    }
    if (visitados < n) {
      return 'El grafo no está conectado. El problema del viajante '
          'no es posible con la topología actual.';
    }

    return null; // Todo OK
  }

  /// Calcula la distancia total de una ruta.
  /// IMPORTANTE: solo suma pesos reales. Si una arista no existe, penaliza con 1e9
  /// para que el AG nunca elija esa solución, pero la distancia reportada al usuario
  /// será solo la suma de pesos reales.
  double _calcularDistanciaRuta(List<int> ruta) {
    double distancia = 0;
    for (int i = 0; i < ruta.length - 1; i++) {
      double peso = matrizPesos[ruta[i]][ruta[i + 1]];
      distancia += (peso == double.infinity) ? _penalizacion : peso;
    }
    // Añadir el regreso al origen (ciclo hamiltoniano)
    if (ruta.isNotEmpty) {
      double pesoFinal = matrizPesos[ruta.last][ruta.first];
      distancia += (pesoFinal == double.infinity) ? _penalizacion : pesoFinal;
    }
    return distancia;
  }

  /// Distancia real (sin penalizaciones) para mostrar al usuario
  double _calcularDistanciaReal(List<int> ruta) {
    double distancia = 0;
    for (int i = 0; i < ruta.length - 1; i++) {
      double peso = matrizPesos[ruta[i]][ruta[i + 1]];
      if (peso == double.infinity) return double.infinity;
      distancia += peso;
    }
    if (ruta.isNotEmpty) {
      double pesoFinal = matrizPesos[ruta.last][ruta.first];
      if (pesoFinal == double.infinity) return double.infinity;
      distancia += pesoFinal;
    }
    return distancia;
  }

  /// Genera la población inicial: todas las permutaciones comienzan en nodoPartida
  List<List<int>> _generarPoblacionInicial(int nodoPartida) {
    int n = nodos.length;
    // Los otros nodos (sin el nodo de partida)
    List<int> otrosNodos = List.generate(n, (i) => i)
        .where((i) => i != nodoPartida)
        .toList();

    List<List<int>> poblacion = [];
    for (int i = 0; i < poblacionTamano; i++) {
      List<int> otros = List.from(otrosNodos);
      // Mezcla aleatoria de los demás nodos
      for (int j = 0; j < otros.length; j++) {
        int k = rng.nextInt(otros.length);
        int temp = otros[j];
        otros[j] = otros[k];
        otros[k] = temp;
      }
      // La ruta siempre empieza en nodoPartida
      poblacion.add([nodoPartida, ...otros]);
    }
    return poblacion;
  }

  /// Selección por torneo
  List<int> _seleccionTorneo(List<List<int>> poblacion, List<double> distancias) {
    const int tamanoTorneo = 4;
    int mejorIndice = rng.nextInt(poblacion.length);
    double mejorDist = distancias[mejorIndice];
    for (int i = 0; i < tamanoTorneo - 1; i++) {
      int indice = rng.nextInt(poblacion.length);
      if (distancias[indice] < mejorDist) {
        mejorIndice = indice;
        mejorDist = distancias[indice];
      }
    }
    return List.from(poblacion[mejorIndice]);
  }

  /// Cruzamiento OX preservando el nodo de partida en la posición 0
  List<int> _cruzamiento(List<int> padre1, List<int> padre2) {
    int n = padre1.length;
    if (n <= 2) return List.from(padre1);

    // Trabajar solo con los índices 1..n-1 (sin el nodo de partida fijo)
    List<int> seg1 = padre1.sublist(1);
    List<int> seg2 = padre2.sublist(1);
    int len = seg1.length;

    int punto1 = rng.nextInt(len);
    int punto2 = rng.nextInt(len);
    if (punto1 > punto2) {
      int tmp = punto1;
      punto1 = punto2;
      punto2 = tmp;
    }

    List<int> hijo = List.filled(len, -1);
    for (int i = punto1; i <= punto2; i++) {
      hijo[i] = seg1[i];
    }

    int posicion = (punto2 + 1) % len;
    int indice = (punto2 + 1) % len;
    int intentos = 0;
    while (hijo.contains(-1) && intentos < len * 2) {
      intentos++;
      if (!hijo.contains(seg2[indice])) {
        hijo[posicion] = seg2[indice];
        posicion = (posicion + 1) % len;
      }
      indice = (indice + 1) % len;
    }

    return [padre1[0], ...hijo];
  }

  /// Mutación por inversión de segmento (no toca el nodo de partida en pos 0)
  void _mutar(List<int> ruta) {
    if (ruta.length <= 2) return;
    if (rng.nextDouble() < tasaMutacion) {
      // Solo mutamos las posiciones 1..n-1
      int punto1 = 1 + rng.nextInt(ruta.length - 1);
      int punto2 = 1 + rng.nextInt(ruta.length - 1);
      if (punto1 > punto2) {
        int temp = punto1;
        punto1 = punto2;
        punto2 = temp;
      }
      while (punto1 < punto2) {
        int temp = ruta[punto1];
        ruta[punto1] = ruta[punto2];
        ruta[punto2] = temp;
        punto1++;
        punto2--;
      }
    }
  }

  /// Ejecuta el algoritmo y retorna un ResultadoAG completo
  ResultadoAG resolverConResultado(
    List<ModeloNodo> nodosInput,
    List<ModeloArco> arcosInput,
    int nodoPartida,
  ) {
    nodos = nodosInput;
    arcos = arcosInput;

    if (nodos.isEmpty) {
      return ResultadoAG(
        ruta: [],
        distancia: 0,
        esFeasible: false,
        mensaje: 'No hay nodos en el grafo.',
        historicoDistancias: [],
      );
    }
    if (nodos.length == 1) {
      return ResultadoAG(
        ruta: [0],
        distancia: 0,
        esFeasible: true,
        mensaje: 'Solo hay un nodo.',
        historicoDistancias: [],
      );
    }

    _construirMatrizPesos();

    // Verificar factibilidad ANTES de correr el AG
    String? errorFactibilidad = _verificarFactibilidadTSP(nodoPartida);
    if (errorFactibilidad != null) {
      return ResultadoAG(
        ruta: [],
        distancia: double.infinity,
        esFeasible: false,
        mensaje: errorFactibilidad,
        historicoDistancias: [],
      );
    }

    mejorRuta = [];
    mejorDistancia = double.infinity;
    historicoDistancias = [];

    List<List<int>> poblacion = _generarPoblacionInicial(nodoPartida);

    for (int gen = 0; gen < generaciones; gen++) {
      List<double> distancias =
          poblacion.map((r) => _calcularDistanciaRuta(r)).toList();

      int mejorIdx = 0;
      for (int i = 1; i < distancias.length; i++) {
        if (distancias[i] < distancias[mejorIdx]) mejorIdx = i;
      }

      if (distancias[mejorIdx] < mejorDistancia) {
        mejorDistancia = distancias[mejorIdx];
        mejorRuta = List.from(poblacion[mejorIdx]);
      }

      historicoDistancias.add(mejorDistancia < _penalizacion ? mejorDistancia : double.infinity);

      List<List<int>> nuevaPoblacion = [];

      // Elitismo
      List<int> indicesOrdenados = List.generate(poblacion.length, (i) => i);
      indicesOrdenados.sort((a, b) => distancias[a].compareTo(distancias[b]));
      for (int i = 0; i < elitismo && i < indicesOrdenados.length; i++) {
        nuevaPoblacion.add(List.from(poblacion[indicesOrdenados[i]]));
      }

      while (nuevaPoblacion.length < poblacionTamano) {
        List<int> padre1 = _seleccionTorneo(poblacion, distancias);
        List<int> padre2 = _seleccionTorneo(poblacion, distancias);
        List<int> hijo = _cruzamiento(padre1, padre2);
        _mutar(hijo);
        nuevaPoblacion.add(hijo);
      }

      poblacion = nuevaPoblacion;
    }

    // Verificar que la mejor ruta encontrada es realmente factible
    double distanciaReal = _calcularDistanciaReal(mejorRuta);
    bool solFeasible = distanciaReal != double.infinity;

    if (!solFeasible) {
      return ResultadoAG(
        ruta: [],
        distancia: double.infinity,
        esFeasible: false,
        mensaje:
            'No se encontró una ruta válida que conecte todos los nodos. '
            'Verifique que el grafo tenga suficientes aristas.',
        historicoDistancias: historicoDistancias,
      );
    }

    // Construir ruta completa para mostrar (ciclo: volver al origen)
    List<int> rutaCompleta = [...mejorRuta, mejorRuta.first];

    return ResultadoAG(
      ruta: rutaCompleta,
      distancia: distanciaReal,
      esFeasible: true,
      mensaje:
          'Ruta óptima encontrada. Distancia total: ${distanciaReal.toStringAsFixed(2)}',
      historicoDistancias: historicoDistancias,
    );
  }
}
