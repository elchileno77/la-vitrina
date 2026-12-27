# La Vitrina

Juego de modas en 3D vertical para celular: eliges prenda y tela, cortas el molde con el dedo y tu modelo desfila ante tres jurados. Godot 4.7.2, GDScript, renderizador Compatibility, sin addons. El nombre es provisional.

## Jugar

`godot --path .` (la primera vez: `godot --headless --path . --import`).

- **Encargos:** 20, cada uno con lo que pide el jurado. Gana quien convence a dos de tres.
- **Camarín:** tres modelos, cada una con 50 rostros para elegir, forma de ojos, nariz y boca intercambiable, 4 pieles, 12 cortes, 16 colores de pelo con mechas (balayage, rayitos o frontales), 8 colores de ojos, 14 de labios con acabado y volumen, sombra, rubor, delineador, cejas, pestañas, uñas, lentes, aros, collares, pulseras, tiara, cartera, guantes y zapatos. Se gira arrastrando el dedo o con «Girar 360°».
- **Mis modelos:** cada personaje se guarda con nombre, terminado o en borrador, y se retoma cuando se quiera.
- **Biblioteca:** los cortes, lentes y colores son paquetes .zip que se cargan (uno o varios) y se eliminan desde el juego. Formato en `docs/BIBLIOTECA.md`.
- **Versión nueva:** al abrir, el juego consulta las publicaciones de GitHub y ofrece «Actualizar». No envía datos de la persona.

## Dónde está cada cosa

- `src/nucleo/`: reglas, partida, corte, moldes, aspecto y avance. No conoce pantallas.
- `src/vistas/`: sala 3D, personas, mesa de corte e interfaz. `src/sombras/`: tela, piel con maquillaje y pelo.
- `tools/blender/`: de dónde salen los modelos. Ver `docs/ASSETS.md`.
- `docs/DISENO.md`: mecánica y límites conocidos.

## Probar

    godot --headless --path . -s tests/test_nucleo.gd
    godot --headless --path . -s tests/test_flujo.gd
    godot --headless --path . -s tests/test_caminata.gd      # que el pie no resbale y las articulaciones sean humanas
    godot --headless --path . -s tools/recorrido.gd -- 9     # juega el encargo 9 completo, con toques
    godot --path . --resolution 450x800 -s tools/fotos_camarin.gd   # fotos en build/fotos
    godot --path . --resolution 450x800 -s tools/medir.gd    # cuadros por segundo

## Exportar

    godot --headless --path . --export-release Linux build/linux/la-vitrina.x86_64
    godot --headless --path . --export-release Android build/la-vitrina.apk   # con las variables de firma

`tools/exportar.sh` hace las dos y firma el APK. La clave vive en `~/.config/la-vitrina/`, fuera del repositorio: **respáldala**. Si se pierde, nadie podrá actualizar sin desinstalar y perder su avance.

Para publicar: subir `config/version` en `project.godot`, `version/name` y `version/code` en `export_presets.cfg`, y correr `tools/exportar.sh` y `tools/publicar.sh`.
