import 'dart:math';
import 'package:flutter/material.dart';
import 'package:grafo/algoritmo_genetico.dart';
import 'package:grafo/graficos/dibuja_nodo.dart';
import 'package:grafo/modelo_nodo.dart';

// ─────────────────────────── Paleta de colores ───────────────────────────────
class _Paleta {
  static const Color fondo = Color(0xFF121212);
  static const Color superficieTarjeta = Color(0xFF1E1E2E);
  static const Color primario = Color(0xFF7C83FD);
  static const Color secundario = Color(0xFF26C6DA);
  static const Color peligro = Color(0xFFEF5350);
  static const Color exito = Color(0xFF66BB6A);
  static const Color advertencia = Color(0xFFFFCA28);
  static const Color textoClaro = Color(0xFFECEFF1);
  static const Color textoTenue = Color(0xFF90A4AE);
}

// ─────────────────────────── Modelo de nodo ──────────────────────────────────
enum ModoEdicion { agregar, eliminar, mover, conectar, editar }

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> with TickerProviderStateMixin {
  // ── Estado del grafo ──────────────────────────────────────────────────────
  List<ModeloNodo> vNodo = [];
  List<ModeloArco> vArco = [];
  int contadorNodos = 1;
  int primerNodoArco = -1;
  int nodoEnMovimiento = -1;
  int arcoEnArrastre = -1;

  // ── Modo de edición ───────────────────────────────────────────────────────
  ModoEdicion modo = ModoEdicion.agregar;

  // ── Estado del algoritmo ──────────────────────────────────────────────────
  List<int> rutaOptima = [];
  double distanciaOptima = 0.0;
  bool procesandoAlgoritmo = false;
  bool rutaCompleta = false;
  bool animacionPausada = false;
  int nodoPartida = -1;
  String? mensajeResultado;

  // ── Pantalla actual ───────────────────────────────────────────────────────
  int _pantallaActual = 0; // 0=canvas, 1=info, 2=config

  // ── Parámetros del AG ────────────────────────────────────────────────────
  int poblacion = 80;
  int generaciones = 300;
  double tasaMutacion = 0.15;

  // ── Animación ─────────────────────────────────────────────────────────────
  late AnimationController _rutaAnimController;
  late ChangeNotifier _repaintNotifier;

  @override
  void initState() {
    super.initState();
    _repaintNotifier = ChangeNotifier();
    _rutaAnimController =
        AnimationController(duration: const Duration(seconds: 5), vsync: this)
          ..addStatusListener((status) {
            if (status == AnimationStatus.completed) {
              setState(() {
                rutaCompleta = true;
                animacionPausada = false;
              });
              _mostrarResultadoFinal();
            }
          })
          ..addListener(() {
            _repaintNotifier.notifyListeners();
          });
  }

  @override
  void dispose() {
    _rutaAnimController.dispose();
    _repaintNotifier.dispose();
    super.dispose();
  }

  // ─────────────────────────── BUILD ───────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _Paleta.fondo,
      appBar: _buildAppBar(),
      body: _buildBody(),
      bottomNavigationBar: _buildBottomNav(),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: _Paleta.superficieTarjeta,
      elevation: 0,
      title: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [_Paleta.primario, _Paleta.secundario],
              ),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(Icons.route, color: Colors.white, size: 20),
          ),
          const SizedBox(width: 10),
          const Expanded(
            child: Text(
              'TSP — Viajante Genético',
              style: TextStyle(
                color: _Paleta.textoClaro,
                fontSize: 17,
                fontWeight: FontWeight.w600,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
      actions: [
        if (_pantallaActual == 0) ...[
          SizedBox(width: 140, child: _buildChipModo()),
          const SizedBox(width: 4),
        ],
        if (rutaOptima.isNotEmpty && _pantallaActual == 0)
          IconButton(
            tooltip: 'Limpiar resultado',
            icon: const Icon(
              Icons.cleaning_services,
              color: _Paleta.textoTenue,
            ),
            onPressed: _limpiarResultado,
          ),
        IconButton(
          tooltip: 'Limpiar todo',
          icon: const Icon(Icons.delete_sweep, color: _Paleta.textoTenue),
          onPressed: _confirmarLimpiarTodo,
        ),
      ],
    );
  }

  Widget _buildChipModo() {
    final labels = {
      ModoEdicion.agregar: (
        'Agregar',
        Icons.add_circle_outline,
        _Paleta.primario,
      ),
      ModoEdicion.eliminar: (
        'Eliminar',
        Icons.remove_circle_outline,
        _Paleta.peligro,
      ),
      ModoEdicion.mover: ('Mover', Icons.open_with, _Paleta.advertencia),
      ModoEdicion.conectar: ('Conectar', Icons.link, _Paleta.secundario),
      ModoEdicion.editar: ('Editar', Icons.edit, _Paleta.exito),
    };
    final info = labels[modo]!;
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: info.$3.withAlpha(30),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: info.$3.withAlpha(100)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(info.$2, size: 13, color: info.$3),
            const SizedBox(width: 3),
            Expanded(
              child: Text(
                info.$1,
                style: TextStyle(color: info.$3, fontSize: 11),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody() {
    switch (_pantallaActual) {
      case 1:
        return _buildPantallaInfo();
      case 2:
        return _buildPantallaConfig();
      default:
        return _buildPantallaCanvas();
    }
  }

  // ── Pantalla principal: Canvas ─────────────────────────────────────────────
  Widget _buildPantallaCanvas() {
    return GestureDetector(
      onPanDown: _onPanDown,
      onPanUpdate: _onPanUpdate,
      onPanEnd: _onPanEnd,
      behavior: HitTestBehavior.translucent,
      child: Stack(
        children: [
          // Canvas del grafo - usa ListenableBuilder para repaint durante animación
          Positioned.fill(
            child: ListenableBuilder(
              listenable: _repaintNotifier,
              builder: (context, _) {
                return CustomPaint(
                  painter: DibujaNodo(
                    vNodo,
                    vArco,
                    _rutaAnimController.value,
                    rutaOptima,
                    distanciaOptima,
                    _rutaAnimController.isAnimating,
                    rutaCompleta,
                    nodoPartida,
                    primerNodoArco,
                  ),
                );
              },
            ),
          ),

          // Panel de estado / controles de animación
          if (procesandoAlgoritmo)
            Positioned(
              bottom: 20,
              left: 20,
              right: 20,
              child: _buildTarjetaProcesando(),
            ),

          if (!procesandoAlgoritmo && rutaOptima.isNotEmpty)
            Positioned(
              bottom: 20,
              left: 20,
              right: 20,
              child: _buildTarjetaResultado(),
            ),

          // Hint del modo conectar
          if (modo == ModoEdicion.conectar && primerNodoArco >= 0)
            Positioned(
              top: 12,
              left: 20,
              right: 20,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: _Paleta.advertencia.withAlpha(220),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    'Nodo "${vNodo[primerNodoArco].mensaje}" seleccionado — toca el destino',
                    style: const TextStyle(
                      color: Colors.black87,
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 2,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTarjetaProcesando() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _Paleta.superficieTarjeta,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _Paleta.primario.withAlpha(80)),
        boxShadow: [
          BoxShadow(color: Colors.black.withAlpha(80), blurRadius: 12),
        ],
      ),
      child: Row(
        children: [
          SizedBox(
            width: 28,
            height: 28,
            child: CircularProgressIndicator(
              valueColor: const AlwaysStoppedAnimation(_Paleta.primario),
              strokeWidth: 3,
            ),
          ),
          const SizedBox(width: 14),
          const Text(
            'Ejecutando algoritmo genético…',
            style: TextStyle(color: _Paleta.textoClaro, fontSize: 14),
          ),
        ],
      ),
    );
  }

  Widget _buildTarjetaResultado() {
    bool hayAnimacion =
        _rutaAnimController.isAnimating || _rutaAnimController.value > 0;
    String nodoPartidaNombre = nodoPartida >= 0 && nodoPartida < vNodo.length
        ? vNodo[nodoPartida].mensaje
        : '?';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: _Paleta.superficieTarjeta,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _Paleta.exito.withAlpha(80)),
        boxShadow: [
          BoxShadow(color: Colors.black.withAlpha(80), blurRadius: 12),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.check_circle, color: _Paleta.exito, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Ruta óptima  ·  Inicio: $nodoPartidaNombre  ·  '
                  '${distanciaOptima.toStringAsFixed(2)} unidades',
                  style: const TextStyle(
                    color: _Paleta.textoClaro,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          // Ruta textual
          Text(
            _rutaTexto(),
            style: const TextStyle(
              color: _Paleta.textoTenue,
              fontSize: 12,
              fontFamily: 'monospace',
            ),
          ),
          const SizedBox(height: 10),
          // Controles de animación
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (!rutaCompleta) ...[
                _botonControl(
                  icon: animacionPausada ? Icons.play_arrow : Icons.pause,
                  label: animacionPausada ? 'Continuar' : 'Pausar',
                  color: _Paleta.advertencia,
                  onTap: _togglePausa,
                ),
                const SizedBox(width: 8),
                _botonControl(
                  icon: Icons.replay,
                  label: 'Reiniciar',
                  color: _Paleta.primario,
                  onTap: _reiniciarAnimacion,
                ),
              ],
              if (rutaCompleta)
                _botonControl(
                  icon: Icons.replay,
                  label: 'Ver animación',
                  color: _Paleta.primario,
                  onTap: _reiniciarAnimacion,
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _botonControl({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: color.withAlpha(30),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withAlpha(120)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 16),
            const SizedBox(width: 4),
            Text(label, style: TextStyle(color: color, fontSize: 12)),
          ],
        ),
      ),
    );
  }

  // ── Pantalla de información ────────────────────────────────────────────────
  Widget _buildPantallaInfo() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _seccionTitulo('¿Qué es el TSP?'),
          _parrafo(
            'El Problema del Viajante (TSP) consiste en encontrar la ruta más corta '
            'que visita todos los nodos exactamente una vez y regresa al punto de partida. '
            'Es un problema NP-difícil, lo que significa que no existe un algoritmo '
            'eficiente conocido para resolverlo en todos los casos.',
          ),
          const SizedBox(height: 16),
          _seccionTitulo('Algoritmos Genéticos'),
          _parrafo(
            'Los Algoritmos Genéticos (AG) son métodos de búsqueda inspirados en la '
            'evolución natural. Mantienen una población de soluciones candidatas que '
            'evolucionan generación a generación mediante operadores de selección, '
            'cruzamiento y mutación.',
          ),
          const SizedBox(height: 12),
          _infoChip(
            Icons.group,
            'Selección por torneo',
            'Elige los mejores individuos para reproducirse',
          ),
          _infoChip(
            Icons.merge,
            'Cruzamiento OX',
            'Combina genes de dos padres preservando el orden',
          ),
          _infoChip(
            Icons.shuffle,
            'Mutación por inversión',
            'Invierte un segmento aleatorio de la ruta',
          ),
          _infoChip(
            Icons.star,
            'Elitismo',
            'Los mejores individuos pasan directamente a la siguiente generación',
          ),
          const SizedBox(height: 16),
          _seccionTitulo('Instrucciones de uso'),
          _instruccion(
            Icons.add_circle_outline,
            _Paleta.primario,
            'Agregar',
            'Toca el canvas para agregar un nuevo nodo.',
          ),
          _instruccion(
            Icons.link,
            _Paleta.secundario,
            'Conectar',
            'Toca un nodo, luego toca otro para crear una arista. Ingresas el peso.',
          ),
          _instruccion(
            Icons.open_with,
            _Paleta.advertencia,
            'Mover',
            'Arrastra un nodo para reposicionarlo. Arrastra una arista para curvarla.',
          ),
          _instruccion(
            Icons.edit,
            _Paleta.exito,
            'Editar',
            'Toca un nodo o arista para editar su nombre/peso.',
          ),
          _instruccion(
            Icons.remove_circle_outline,
            _Paleta.peligro,
            'Eliminar',
            'Toca un nodo o arista para eliminarlo.',
          ),
          _instruccion(
            Icons.biotech,
            _Paleta.primario,
            'Ejecutar AG',
            'Presiona el botón verde. Selecciona el nodo de partida y listo.',
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Widget _seccionTitulo(String texto) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      texto,
      style: const TextStyle(
        color: _Paleta.textoClaro,
        fontSize: 18,
        fontWeight: FontWeight.bold,
      ),
    ),
  );

  Widget _parrafo(String texto) => Text(
    texto,
    style: const TextStyle(
      color: _Paleta.textoTenue,
      fontSize: 14,
      height: 1.5,
    ),
  );

  Widget _infoChip(IconData icon, String titulo, String desc) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: _Paleta.primario.withAlpha(30),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, color: _Paleta.primario, size: 18),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                titulo,
                style: const TextStyle(
                  color: _Paleta.textoClaro,
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                ),
              ),
              Text(
                desc,
                style: const TextStyle(color: _Paleta.textoTenue, fontSize: 13),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _instruccion(IconData icon, Color color, String titulo, String desc) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: RichText(
                text: TextSpan(
                  style: const TextStyle(fontSize: 13),
                  children: [
                    TextSpan(
                      text: '$titulo: ',
                      style: TextStyle(
                        color: color,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    TextSpan(
                      text: desc,
                      style: const TextStyle(color: _Paleta.textoTenue),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );

  // ── Pantalla de configuración ─────────────────────────────────────────────
  Widget _buildPantallaConfig() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _seccionTitulo('Parámetros del Algoritmo Genético'),
          const SizedBox(height: 8),
          _sliderConfig(
            'Tamaño de población',
            poblacion.toDouble(),
            10,
            200,
            (v) => setState(() => poblacion = v.round()),
            '${poblacion}',
          ),
          _sliderConfig(
            'Generaciones',
            generaciones.toDouble(),
            50,
            1000,
            (v) => setState(() => generaciones = v.round()),
            '$generaciones',
          ),
          _sliderConfig(
            'Tasa de mutación',
            tasaMutacion,
            0.01,
            0.5,
            (v) => setState(() => tasaMutacion = v),
            '${(tasaMutacion * 100).toStringAsFixed(0)}%',
          ),
          const SizedBox(height: 24),
          _seccionTitulo('Estadísticas del grafo'),
          _statRow('Nodos', '${vNodo.length}'),
          _statRow('Aristas', '${vArco.length}'),
          if (rutaOptima.isNotEmpty) ...[
            _statRow('Nodos en ruta', '${rutaOptima.length - 1}'),
            _statRow('Distancia óptima', distanciaOptima.toStringAsFixed(2)),
            _statRow(
              'Nodo de partida',
              nodoPartida >= 0 && nodoPartida < vNodo.length
                  ? vNodo[nodoPartida].mensaje
                  : '-',
            ),
          ],
        ],
      ),
    );
  }

  Widget _sliderConfig(
    String label,
    double value,
    double min,
    double max,
    ValueChanged<double> onChanged,
    String display,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                label,
                style: const TextStyle(color: _Paleta.textoClaro, fontSize: 14),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: _Paleta.primario.withAlpha(40),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  display,
                  style: const TextStyle(
                    color: _Paleta.primario,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
          SliderTheme(
            data: SliderThemeData(
              activeTrackColor: _Paleta.primario,
              inactiveTrackColor: _Paleta.primario.withAlpha(40),
              thumbColor: _Paleta.primario,
              overlayColor: _Paleta.primario.withAlpha(30),
            ),
            child: Slider(
              value: value,
              min: min,
              max: max,
              onChanged: onChanged,
            ),
          ),
        ],
      ),
    );
  }

  Widget _statRow(String label, String value) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(color: _Paleta.textoTenue, fontSize: 14),
        ),
        Text(
          value,
          style: const TextStyle(
            color: _Paleta.textoClaro,
            fontWeight: FontWeight.w600,
            fontSize: 14,
          ),
        ),
      ],
    ),
  );

  // ── Bottom Nav ─────────────────────────────────────────────────────────────
  Widget _buildBottomNav() {
    return Container(
      decoration: BoxDecoration(
        color: _Paleta.superficieTarjeta,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(60),
            blurRadius: 8,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Row(
            children: [
              // Botones de modo (solo en canvas)
              if (_pantallaActual == 0) ...[
                Flexible(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _modoBtn(
                          ModoEdicion.agregar,
                          Icons.add_circle_outline,
                          'Nodo',
                        ),
                        _modoBtn(ModoEdicion.conectar, Icons.link, 'Arista'),
                        _modoBtn(ModoEdicion.mover, Icons.open_with, 'Mover'),
                        _modoBtn(ModoEdicion.editar, Icons.edit, 'Editar'),
                        _modoBtn(
                          ModoEdicion.eliminar,
                          Icons.remove_circle_outline,
                          'Borrar',
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                _ejecutarBtn(),
              ],
              const Spacer(),
              // Navegación de pantallas (siempre visible)
              _navBtn(0, Icons.hub, 'Grafo'),
              _navBtn(1, Icons.info_outline, 'Info'),
              _navBtn(2, Icons.settings, 'Config'),
            ],
          ),
        ),
      ),
    );
  }

  Widget _modoBtn(ModoEdicion m, IconData icon, String tooltip) {
    bool activo = modo == m;
    final colores = {
      ModoEdicion.agregar: _Paleta.primario,
      ModoEdicion.eliminar: _Paleta.peligro,
      ModoEdicion.mover: _Paleta.advertencia,
      ModoEdicion.conectar: _Paleta.secundario,
      ModoEdicion.editar: _Paleta.exito,
    };
    Color c = colores[m]!;
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        onTap: () => setState(() {
          modo = m;
          if (m != ModoEdicion.conectar) primerNodoArco = -1;
        }),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          margin: const EdgeInsets.symmetric(horizontal: 3),
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: activo ? c.withAlpha(40) : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            border: activo ? Border.all(color: c, width: 1.5) : null,
          ),
          child: Icon(icon, color: activo ? c : _Paleta.textoTenue, size: 22),
        ),
      ),
    );
  }

  Widget _ejecutarBtn() {
    return Tooltip(
      message: 'Ejecutar algoritmo genético',
      child: GestureDetector(
        onTap: procesandoAlgoritmo ? null : _ejecutarAlgoritmoGenetico,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            gradient: procesandoAlgoritmo
                ? null
                : const LinearGradient(
                    colors: [_Paleta.primario, _Paleta.secundario],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
            color: procesandoAlgoritmo
                ? _Paleta.textoTenue.withAlpha(60)
                : null,
            borderRadius: BorderRadius.circular(14),
            boxShadow: procesandoAlgoritmo
                ? []
                : [
                    BoxShadow(
                      color: _Paleta.primario.withAlpha(80),
                      blurRadius: 8,
                    ),
                  ],
          ),
          child: procesandoAlgoritmo
              ? const Center(
                  child: SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      valueColor: AlwaysStoppedAnimation(Colors.white),
                    ),
                  ),
                )
              : const Icon(Icons.biotech, color: Colors.white, size: 24),
        ),
      ),
    );
  }

  Widget _navBtn(int index, IconData icon, String label) {
    bool activo = _pantallaActual == index;
    return GestureDetector(
      onTap: () => setState(() => _pantallaActual = index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        margin: const EdgeInsets.symmetric(horizontal: 3),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: activo ? _Paleta.primario.withAlpha(30) : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              color: activo ? _Paleta.primario : _Paleta.textoTenue,
              size: 20,
            ),
            Text(
              label,
              style: TextStyle(
                color: activo ? _Paleta.primario : _Paleta.textoTenue,
                fontSize: 10,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─────────────────────────── GESTURAS ────────────────────────────────────
  void _onPanDown(DragDownDetails desp) {
    // Convertir coordenadas globales a locales del canvas
    final RenderBox renderBox = context.findRenderObject() as RenderBox;
    final Offset localOffset = renderBox.globalToLocal(desp.globalPosition);

    double x = localOffset.dx;
    double y = localOffset.dy;

    setState(() {
      switch (modo) {
        case ModoEdicion.agregar:
          vNodo.add(
            ModeloNodo(
              contadorNodos.toString(),
              x,
              y,
              28,
              const Color(0xFF5C6BC0),
            ),
          );
          contadorNodos++;
          break;

        case ModoEdicion.eliminar:
          int posNodo = _buscaNodo(x, y);
          if (posNodo >= 0) {
            // Eliminar nodo y reindexar arcos
            vNodo.removeAt(posNodo);
            vArco.removeWhere(
              (a) => a.nodoOrigen == posNodo || a.nodoDestino == posNodo,
            );
            // Reindexar
            for (var a in vArco) {
              if (a.nodoOrigen > posNodo) a.nodoOrigen--;
              if (a.nodoDestino > posNodo) a.nodoDestino--;
            }
            _limpiarResultado();
          } else {
            int posArco = _buscaArco(x, y);
            if (posArco >= 0) {
              vArco.removeAt(posArco);
              _limpiarResultado();
            }
          }
          break;

        case ModoEdicion.mover:
          nodoEnMovimiento = _buscaNodo(x, y);
          if (nodoEnMovimiento < 0) {
            arcoEnArrastre = _buscaArco(x, y);
          }
          break;

        case ModoEdicion.conectar:
          int posicion = _buscaNodo(x, y);
          if (posicion >= 0) {
            if (primerNodoArco < 0) {
              primerNodoArco = posicion;
            } else if (primerNodoArco != posicion) {
              // Evitar duplicados
              bool existe = vArco.any(
                (a) =>
                    (a.nodoOrigen == primerNodoArco &&
                        a.nodoDestino == posicion) ||
                    (a.nodoOrigen == posicion &&
                        a.nodoDestino == primerNodoArco),
              );
              if (existe) {
                _mostrarSnackbar(
                  'Ya existe una arista entre esos nodos',
                  isError: true,
                );
              } else {
                _mostrarDialogoPeso(primerNodoArco, posicion);
              }
              primerNodoArco = -1;
            } else {
              primerNodoArco = -1;
            }
          }
          break;

        case ModoEdicion.editar:
          int posNodo = _buscaNodo(x, y);
          if (posNodo >= 0) {
            _mostrarDialogoEditarNodo(posNodo);
          } else {
            int posArco = _buscaArco(x, y);
            if (posArco >= 0) _mostrarDialogoEditarPeso(posArco);
          }
          break;
      }
    });
  }

  void _onPanUpdate(DragUpdateDetails desp) {
    // Convertir coordenadas globales a locales del canvas
    final RenderBox renderBox = context.findRenderObject() as RenderBox;
    final Offset localOffset = renderBox.globalToLocal(desp.globalPosition);

    setState(() {
      if (modo == ModoEdicion.mover) {
        if (nodoEnMovimiento >= 0 && nodoEnMovimiento < vNodo.length) {
          vNodo[nodoEnMovimiento].x = localOffset.dx;
          vNodo[nodoEnMovimiento].y = localOffset.dy;
        } else if (arcoEnArrastre >= 0 && arcoEnArrastre < vArco.length) {
          _actualizarCurvaturaArco(arcoEnArrastre, localOffset);
        }
      }
    });
  }

  void _onPanEnd(DragEndDetails _) {
    setState(() {
      nodoEnMovimiento = -1;
      arcoEnArrastre = -1;
    });
  }

  void _actualizarCurvaturaArco(int idx, Offset touch) {
    int o = vArco[idx].nodoOrigen;
    int d = vArco[idx].nodoDestino;
    if (o < 0 || o >= vNodo.length || d < 0 || d >= vNodo.length) return;
    double x1 = vNodo[o].x, y1 = vNodo[o].y;
    double x2 = vNodo[d].x, y2 = vNodo[d].y;
    double dx = x2 - x1, dy = y2 - y1;
    double dist = sqrt(dx * dx + dy * dy);
    if (dist == 0) return;
    double perpX = -dy / dist, perpY = dx / dist;
    double midX = (x1 + x2) / 2, midY = (y1 + y2) / 2;
    double tDX = touch.dx - midX, tDY = touch.dy - midY;
    double proyeccion = tDX * perpX + tDY * perpY;
    vArco[idx].curvatura = (proyeccion / (dist / 2)).clamp(-2.0, 2.0);
  }

  // ─────────────────────────── BÚSQUEDA ────────────────────────────────────
  int _buscaNodo(double x, double y) {
    for (int i = 0; i < vNodo.length; i++) {
      double d = sqrt(pow(x - vNodo[i].x, 2) + pow(y - vNodo[i].y, 2));
      if (d < vNodo[i].radio + 8) return i;
    }
    return -1;
  }

  int _buscaArco(double x, double y) {
    for (int i = 0; i < vArco.length; i++) {
      int o = vArco[i].nodoOrigen, d = vArco[i].nodoDestino;
      if (o < 0 || o >= vNodo.length || d < 0 || d >= vNodo.length) continue;
      double dist = vArco[i].curvatura == 0
          ? _distPuntoLinea(
              x,
              y,
              vNodo[o].x,
              vNodo[o].y,
              vNodo[d].x,
              vNodo[d].y,
            )
          : _distPuntoBezier(
              x,
              y,
              vNodo[o].x,
              vNodo[o].y,
              vNodo[d].x,
              vNodo[d].y,
              vArco[i].curvatura,
            );
      if (dist < 20) return i;
    }
    return -1;
  }

  double _distPuntoLinea(
    double px,
    double py,
    double x1,
    double y1,
    double x2,
    double y2,
  ) {
    double num = ((y2 - y1) * px - (x2 - x1) * py + x2 * y1 - y2 * x1).abs();
    double den = sqrt(pow(y2 - y1, 2) + pow(x2 - x1, 2));
    if (den == 0) return 0;
    // Verificar que el punto de proyección caiga dentro del segmento
    double t = ((px - x1) * (x2 - x1) + (py - y1) * (y2 - y1)) / (den * den);
    if (t < 0 || t > 1) {
      return min(
        sqrt(pow(px - x1, 2) + pow(py - y1, 2)),
        sqrt(pow(px - x2, 2) + pow(py - y2, 2)),
      );
    }
    return num / den;
  }

  double _distPuntoBezier(
    double px,
    double py,
    double x1,
    double y1,
    double x2,
    double y2,
    double curv,
  ) {
    final dx = x2 - x1, dy = y2 - y1;
    final dist = sqrt(dx * dx + dy * dy);
    if (dist == 0) return sqrt(pow(px - x1, 2) + pow(py - y1, 2));
    final perpX = -dy / dist, perpY = dx / dist;
    final cx = (x1 + x2) / 2 + perpX * (dist / 2) * curv;
    final cy = (y1 + y2) / 2 + perpY * (dist / 2) * curv;
    double minDist = double.infinity;
    for (int i = 0; i <= 20; i++) {
      final t = i / 20.0, mt = 1 - t;
      final bx = mt * mt * x1 + 2 * mt * t * cx + t * t * x2;
      final by = mt * mt * y1 + 2 * mt * t * cy + t * t * y2;
      final d = sqrt(pow(px - bx, 2) + pow(py - by, 2));
      if (d < minDist) minDist = d;
    }
    return minDist;
  }

  // ─────────────────────────── ALGORITMO ───────────────────────────────────
  void _ejecutarAlgoritmoGenetico() {
    if (vNodo.length < 2) {
      _mostrarSnackbar('Necesitas al menos 2 nodos', isError: true);
      return;
    }
    _mostrarDialogoSeleccionarNodo();
  }

  void _mostrarDialogoSeleccionarNodo() {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: _Paleta.superficieTarjeta,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Nodo de partida',
                style: TextStyle(
                  color: _Paleta.textoClaro,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'El recorrido iniciará y terminará en este nodo.',
                style: TextStyle(color: _Paleta.textoTenue, fontSize: 13),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.maxFinite,
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: List.generate(vNodo.length, (i) {
                    return GestureDetector(
                      onTap: () {
                        Navigator.of(ctx).pop();
                        _ejecutarAGConNodo(i);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: _Paleta.primario.withAlpha(30),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: _Paleta.primario.withAlpha(120),
                          ),
                        ),
                        child: Text(
                          vNodo[i].mensaje,
                          style: const TextStyle(
                            color: _Paleta.primario,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    );
                  }),
                ),
              ),
              const SizedBox(height: 16),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text(
                    'Cancelar',
                    style: TextStyle(color: _Paleta.textoTenue),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _ejecutarAGConNodo(int nodoInicio) {
    setState(() {
      procesandoAlgoritmo = true;
      rutaOptima = [];
      rutaCompleta = false;
      animacionPausada = false;
      nodoPartida = nodoInicio;
      mensajeResultado = null;
    });

    Future.delayed(const Duration(milliseconds: 100), () {
      try {
        final ag = AlgoritmoGenetico(
          poblacionTamano: poblacion,
          generaciones: generaciones,
          tasaMutacion: tasaMutacion,
          elitismo: 3,
        );

        ResultadoAG resultado = ag.resolverConResultado(
          vNodo,
          vArco,
          nodoInicio,
        );

        if (!mounted) return;

        setState(() {
          procesandoAlgoritmo = false;
          mensajeResultado = resultado.mensaje;
        });

        if (!resultado.esFeasible) {
          _mostrarDialogoError(resultado.mensaje);
          return;
        }

        setState(() {
          rutaOptima = resultado.ruta;
          distanciaOptima = resultado.distancia;
          rutaCompleta = false;
        });

        // Escalar duración al número de segmentos
        int dur = (rutaOptima.length * 1).clamp(3, 20);
        _rutaAnimController.duration = Duration(seconds: dur);
        _rutaAnimController.reset();
        _rutaAnimController.forward();
      } catch (e) {
        if (!mounted) return;
        setState(() => procesandoAlgoritmo = false);
        _mostrarDialogoError('Error inesperado: $e');
      }
    });
  }

  void _mostrarDialogoError(String mensaje) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: _Paleta.superficieTarjeta,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: _Paleta.peligro.withAlpha(30),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.warning_amber_rounded,
                  color: _Paleta.peligro,
                  size: 40,
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Problema no factible',
                style: TextStyle(
                  color: _Paleta.textoClaro,
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                mensaje,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: _Paleta.textoTenue,
                  fontSize: 14,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _Paleta.primario,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text(
                  'Entendido',
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _mostrarResultadoFinal() {
    if (!mounted || rutaOptima.isEmpty) return;
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: _Paleta.superficieTarjeta,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: _Paleta.exito.withAlpha(30),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.emoji_events,
                      color: _Paleta.exito,
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      '¡Recorrido completado!',
                      style: TextStyle(
                        color: _Paleta.textoClaro,
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _statDialogoRow(
                'Distancia total',
                distanciaOptima.toStringAsFixed(2),
              ),
              _statDialogoRow('Nodos visitados', '${rutaOptima.length - 1}'),
              _statDialogoRow(
                'Nodo de partida',
                nodoPartida >= 0 && nodoPartida < vNodo.length
                    ? vNodo[nodoPartida].mensaje
                    : '-',
              ),
              const SizedBox(height: 12),
              const Text(
                'Ruta:',
                style: TextStyle(color: _Paleta.textoTenue, fontSize: 13),
              ),
              const SizedBox(height: 4),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.black.withAlpha(60),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  _rutaTexto(),
                  style: const TextStyle(
                    color: _Paleta.textoClaro,
                    fontSize: 13,
                    fontFamily: 'monospace',
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Align(
                alignment: Alignment.centerRight,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _Paleta.primario,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text(
                    'Cerrar',
                    style: TextStyle(color: Colors.white),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _statDialogoRow(String label, String value) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(color: _Paleta.textoTenue, fontSize: 13),
        ),
        Text(
          value,
          style: const TextStyle(
            color: _Paleta.textoClaro,
            fontWeight: FontWeight.bold,
            fontSize: 13,
          ),
        ),
      ],
    ),
  );

  String _rutaTexto() {
    if (rutaOptima.isEmpty) return '';
    List<String> nombres = rutaOptima
        .where((i) => i >= 0 && i < vNodo.length)
        .map((i) => vNodo[i].mensaje)
        .toList();
    return nombres.join(' → ');
  }

  // ─────────────────────────── CONTROLES ANIMACIÓN ─────────────────────────
  void _togglePausa() {
    setState(() {
      if (_rutaAnimController.isAnimating) {
        _rutaAnimController.stop();
        animacionPausada = true;
      } else {
        _rutaAnimController.forward();
        animacionPausada = false;
      }
    });
  }

  void _reiniciarAnimacion() {
    setState(() {
      rutaCompleta = false;
      animacionPausada = false;
    });
    int dur = (rutaOptima.length * 1).clamp(3, 20);
    _rutaAnimController.duration = Duration(seconds: dur);
    _rutaAnimController.reset();
    _rutaAnimController.forward();
  }

  void _limpiarResultado() {
    setState(() {
      rutaOptima = [];
      distanciaOptima = 0;
      rutaCompleta = false;
      animacionPausada = false;
      nodoPartida = -1;
      mensajeResultado = null;
    });
    _rutaAnimController.reset();
  }

  void _confirmarLimpiarTodo() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _Paleta.superficieTarjeta,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'Limpiar todo',
          style: TextStyle(color: _Paleta.textoClaro),
        ),
        content: const Text(
          '¿Eliminar todos los nodos, aristas y resultados?',
          style: TextStyle(color: _Paleta.textoTenue),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text(
              'Cancelar',
              style: TextStyle(color: _Paleta.textoTenue),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: _Paleta.peligro,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: () {
              Navigator.of(ctx).pop();
              setState(() {
                vNodo.clear();
                vArco.clear();
                contadorNodos = 1;
                primerNodoArco = -1;
                _limpiarResultado();
              });
            },
            child: const Text(
              'Eliminar',
              style: TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  // ─────────────────────────── DIÁLOGOS ─────────────────────────────────────
  void _mostrarDialogoPeso(int nodoOrigen, int nodoDestino) {
    final ctrl = TextEditingController();
    final String origen = vNodo[nodoOrigen].mensaje;
    final String destino = vNodo[nodoDestino].mensaje;
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: _Paleta.superficieTarjeta,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Arista: $origen → $destino',
                style: const TextStyle(
                  color: _Paleta.textoClaro,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: ctrl,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                style: const TextStyle(color: _Paleta.textoClaro),
                decoration: InputDecoration(
                  hintText: 'Peso / distancia',
                  hintStyle: TextStyle(color: _Paleta.textoTenue),
                  filled: true,
                  fillColor: Colors.black.withAlpha(40),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(
                      color: _Paleta.primario.withAlpha(80),
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(
                      color: _Paleta.textoTenue.withAlpha(60),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: const Text(
                      'Cancelar',
                      style: TextStyle(color: _Paleta.textoTenue),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _Paleta.primario,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onPressed: () {
                      double? peso = double.tryParse(ctrl.text);
                      if (peso == null || peso <= 0) {
                        _mostrarSnackbar(
                          'Ingresa un número positivo',
                          isError: true,
                        );
                        return;
                      }
                      setState(() {
                        vArco.add(ModeloArco(nodoOrigen, nodoDestino, peso));
                        _limpiarResultado();
                      });
                      Navigator.of(ctx).pop();
                    },
                    child: const Text(
                      'Agregar',
                      style: TextStyle(color: Colors.white),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _mostrarDialogoEditarNodo(int pos) {
    final ctrl = TextEditingController(text: vNodo[pos].mensaje);
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: _Paleta.superficieTarjeta,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Editar nodo',
                style: TextStyle(
                  color: _Paleta.textoClaro,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: ctrl,
                autofocus: true,
                style: const TextStyle(color: _Paleta.textoClaro),
                decoration: InputDecoration(
                  hintText: 'Nombre del nodo',
                  hintStyle: const TextStyle(color: _Paleta.textoTenue),
                  filled: true,
                  fillColor: Colors.black.withAlpha(40),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: const Text(
                      'Cancelar',
                      style: TextStyle(color: _Paleta.textoTenue),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _Paleta.primario,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onPressed: () {
                      String nombre = ctrl.text.trim();
                      if (nombre.isEmpty) {
                        _mostrarSnackbar(
                          'El nombre no puede estar vacío',
                          isError: true,
                        );
                        return;
                      }
                      setState(() => vNodo[pos].mensaje = nombre);
                      Navigator.of(ctx).pop();
                    },
                    child: const Text(
                      'Guardar',
                      style: TextStyle(color: Colors.white),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _mostrarDialogoEditarPeso(int pos) {
    final ctrlPeso = TextEditingController(text: vArco[pos].peso.toString());
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: _Paleta.superficieTarjeta,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Editar arista',
                style: TextStyle(
                  color: _Paleta.textoClaro,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: ctrlPeso,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                style: const TextStyle(color: _Paleta.textoClaro),
                decoration: InputDecoration(
                  hintText: 'Peso / distancia',
                  hintStyle: const TextStyle(color: _Paleta.textoTenue),
                  filled: true,
                  fillColor: Colors.black.withAlpha(40),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Arrastra la arista en modo "Mover" para ajustar la curvatura',
                style: TextStyle(
                  color: _Paleta.textoTenue.withAlpha(180),
                  fontSize: 11,
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: const Text(
                      'Cancelar',
                      style: TextStyle(color: _Paleta.textoTenue),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _Paleta.primario,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onPressed: () {
                      double? peso = double.tryParse(ctrlPeso.text);
                      if (peso == null || peso <= 0) {
                        _mostrarSnackbar(
                          'Ingresa un número positivo',
                          isError: true,
                        );
                        return;
                      }
                      setState(() {
                        vArco[pos].peso = peso;
                        _limpiarResultado();
                      });
                      Navigator.of(ctx).pop();
                    },
                    child: const Text(
                      'Guardar',
                      style: TextStyle(color: Colors.white),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _mostrarSnackbar(String mensaje, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(mensaje),
        backgroundColor: isError ? _Paleta.peligro : _Paleta.exito,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        duration: const Duration(seconds: 3),
      ),
    );
  }
}
