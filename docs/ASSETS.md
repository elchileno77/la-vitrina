# Origen de los recursos

Nada viene de otro juego. Lo hecho aquí: escenario, telas, boina, bufanda, capa, aros, collar, íconos, moldes y sonidos.

Las bases externas son **CC0** (MakeHuman Community, <https://files.makehumancommunity.org/>). La huella de cada paquete está en `insumos.sha256`.

| Uso en el juego | Pieza original |
|---|---|
| Cuerpos y caras | malla base hm08 de MakeHuman, con proporciones y cuatro caras inventadas por género |
| Pieles | `young_*`, `toigo_light_skin_*_bronze`, `toigo_light_skin_female_freckles` y `onlytheghosts_young_eurasian_female` (CC0), con el torso borrado. `poros.png` es propio (`tools/poros.py`) |
| Polera | `joepal_crude_t-shirt_female`, `elvs_crude_t-shirt_male` |
| Camisa | `female_elegantsuit01`, `male_casualsuit03` |
| Chaqueta | `toigo_female_suit_2`, `toigo_male_suit_3` |
| Suéter | `toigo_fisherman_sweater` |
| Pantalón y campana | `toigo_wool_pants` |
| Short | `female_casualsuit02`, `male_casualsuit03` |
| Falda, sombrero, guantes | `toigo_long_full_skirt`, `fedora01`, `toigo_gloves_medium` |
| Zapatos | `toigo_ankle_boots_*`, `toigo_ballet_flats`, `shoes04` |
| Lentes | `toigo_round_glasses_leopard`, `spamrakuen_tbm_glasses_frames_01` |
| Peinados | `long01`, `ponytail01`, `braid01`, `bob01`, `short01` a `short04`, `afro01`, `toigo_blunt_bob`, `toigo_blunt_bob_with_bangs`, `toigo_inverted_bob`, `faydaen_hair_1` |
| Ojos, cejas y pestañas | `high-poly`, `eyebrow0xx`, `eyelashes01` a `04` |

**Cuidado:** dentro de esos mismos paquetes hay piezas que declaran otra licencia (CC-BY o AGPL). Antes de sumar una, revisar la línea `license` de su `.mhclo`. MPFB, que ajusta las piezas, es GPL: se usa como herramienta y no va en el juego.

La letra es Noto Sans, con su licencia OFL en `assets/fuentes/`.

## Rehacer los modelos

Con los paquetes descomprimidos en `$I/x/<paquete>/` (`I=~/.cache/la-vitrina-insumos`) y MPFB instalado en un perfil de Blender 5.3:

1. `BLENDER_USER_RESOURCES=<perfil> blender -b --python-exit-code 1 -P tools/blender/ajustar.py -- mujer $I $I/ajuste`: cuerpo, caras y piezas a la medida.
2. `blender -b --factory-startup --python-exit-code 1 -P tools/blender/vestir.py -- mujer $I/ajuste`: caída de la tela, dobladillos, sombra propia y exportación. Tarda unos 15 minutos; cada prenda queda guardada y `solo=falda,capa` rehace solo esas.
3. `blender -b --factory-startup -P tools/blender/mascaras.py -- mujer $I/ajuste`: máscaras de maquillaje y uñas.
4. `python3 tools/blender/texturas.py $I`, `python3 tools/empacar.py` (arma `biblioteca/*.zip`) y luego `python3 tools/importar.py`.
5. `blender -b --factory-startup -P tools/blender/modelos.py -- escenario iconos`.

`tools/blender/humano/` es una copia de las utilidades de Patagonia Viva.

## Desde la 0.5.0

- `assets/fuentes/Titulo.ttf`: Noto Serif Display Bold, Google, licencia SIL OFL 1.1 (`assets/fuentes/OFL.txt`).
- `assets/personas/rostro.png`, `afeites.png` y `cejas.png`: propias, las pinta `tools/rostro.py` sobre la malla del rostro; el detalle fino sale de `piel_mujer_0.jpg`.
