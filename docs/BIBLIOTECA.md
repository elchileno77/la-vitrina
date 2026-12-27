# Paquetes de la biblioteca

Un paquete es un `.zip` de hasta 24 MB. Los del juego están en `biblioteca/`; los que carga la persona quedan en `user://biblioteca/`. Eliminar uno cargado borra el archivo; uno del juego se esconde y vuelve con «Reponer». Quien lo tuviera puesto pasa a usar otro.

## Corte de pelo o lentes

| Archivo | Qué es |
|---|---|
| `ficha.json` | los datos de abajo |
| `mujer.glb` y/o `hombre.glb` | una malla de hasta 60.000 vértices, con esqueleto y los nombres de huesos del juego (`Head`, `Neck`…) |
| `hebras.png` | textura con transparencia; en el pelo va en grises, porque el color lo pone el juego |

    {"formato": 1, "id": "mi_corte", "nombre": "Mi corte", "tipo": "peinado", "para": ["mujer"], "licencia": "CC0", "origen": "quién lo hizo"}

`tipo` es `peinado` o `lentes`. `id` lleva solo minúsculas, números y `_`. En el pelo, UV2 guarda el alto desde la coronilla y la profundidad: sin eso no salen bien las mechas ni el corte bajo los gorros (`tools/blender/vestir.py` lo hace).

## Colores

Solo `ficha.json`, con hasta 32 colores (`#rrggbb`, o `#rrggbbaa` para la intensidad):

    {"formato": 1, "id": "neon", "nombre": "Neón", "tipo": "colores", "rasgo": "labios", "licencia": "propia", "colores": ["#ff2bd6e0"]}

`rasgo` es `labios`, `sombra`, `rubor`, `unas` o `color_pelo`.

La ropa todavía no se puede cargar así: depende de los moldes y las reglas del jurado.
