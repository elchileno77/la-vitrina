# Diseño

| Mecánica | Decisión principal | Tema |
|---|---|---|
| Cortar moldes con el dedo y vestir a una persona | En qué prenda gastar la tela buena, que alcanza para pocas | Taller de moda y pasarela |

No coincide en mecánica ni en decisión con las 21 fichas del catálogo de Taller de Barrio.

## Reglas
- Cada prenda y cada tela suman puntos en elegante, cómodo, atrevido o abrigado.
- En la parte destacada la tela vale doble. Los metros son limitados; los retazos no, pero no dan puntos.
- Un corte con 85 % o más de precisión suma 1 al rasgo fuerte de la prenda; bajo 50 %, lo resta.
- Todos los encargos tienen una solución de tres estrellas, comprobada en `tests/test_nucleo.gd`.
- El camarín no da puntos: es solo apariencia.

## Límites conocidos
- La ropa tiene la caída simulada en Blender y en el juego se mueve con el esqueleto; no hay tela viva. Con falda, las piernas dan pasos más cortos para no atravesarla.
- El pelo no se mueve solo.
- Falta probarlo en un teléfono real y con personas.

## Caminata

Es propia, sin capturas de movimiento ajenas. El paso sale de la distancia recorrida y cada pierna se calcula desde el pie, así que lo apoyado no resbala. Referencias:

- Ángulos de cadera, rodilla y tobillo por fase: tabla de marcha normal, <https://pmc.ncbi.nlm.nih.gov/articles/PMC555760/table/T3>.
- Pasarela actual, con menos cruce de piernas: *Classification of Fashion Models' Walking Styles* (Sensors, 2024), <https://www.ncbi.nlm.nih.gov/pmc/articles/PMC11207723/>.
- Rasgos de pasarela, con brazos más quietos: *Biomechanical strategies to maximize gait attractiveness among women* (2023), <https://www.ncbi.nlm.nih.gov/pmc/articles/PMC9932886/>.

La falda y la capa no tienen física: el ruedo sigue a las piernas desde el sombreador.
