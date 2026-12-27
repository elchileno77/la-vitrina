# La Vitrina

Juego de modas en 3D vertical para celular: eliges prenda y tela, cortas el molde con el dedo y tu modelo desfila ante tres jurados. Godot 4.7.2, GDScript, renderizador Compatibility, sin addons. El nombre es provisional.

## Jugar

`godot --path .` (la primera vez: `godot --headless --path . --import`).

- **Encargos:** 20, cada uno con lo que pide el jurado. Gana quien convence a dos de tres.
- **Camarín:** cada una de las tres personas puede ser mujer u hombre, con 4 caras, 4 pieles, 6 peinados, 9 colores de pelo, 4 cejas, 4 pestañas, 4 colores de ojos, labios, sombra, rubor, delineador, uñas, lentes, aros, collar, guantes y zapatos. Arrastrar el dedo la gira. Queda guardado.

## Dónde está cada cosa

- `src/nucleo/`: reglas, partida, corte, moldes, aspecto y avance. No conoce pantallas.
- `src/vistas/`: sala 3D, personas, mesa de corte e interfaz. `src/sombras/`: tela, piel con maquillaje y pelo.
- `tools/blender/`: de dónde salen los modelos. Ver `docs/ASSETS.md`.
- `docs/DISENO.md`: mecánica y límites conocidos.

## Probar

    godot --headless --path . -s tests/test_nucleo.gd
    godot --headless --path . -s tests/test_flujo.gd
    godot --headless --path . -s tools/recorrido.gd -- 9     # juega el encargo 9 completo, con toques
    godot --path . --resolution 450x800 -s tools/fotos_camarin.gd   # fotos en build/fotos
    godot --path . --resolution 450x800 -s tools/medir.gd    # cuadros por segundo

## Exportar

    godot --headless --path . --export-release Linux build/linux/la-vitrina.x86_64
    godot --headless --path . --export-debug Android build/la-vitrina.apk

El APK es de prueba. Antes de publicar hay que cambiar `com.example.lavitrina` y firmarlo con una clave propia.
