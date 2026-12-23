# Consigna personal · dígito 6 · MESA-221063706

**Consigna:** modelar una jerarquía (categorías de producto) con navegación de profundización en Power BI,
justificando si se usa copo de nieve o una jerarquía aplanada.

## Qué se hizo
1. **Origen (ERP):** en Dolibarr las categorías de producto forman un árbol:
   `Calzado` → familias (`Sandalias`, `Zapatillas`, `Botas`, `Zapatos`) → categorías
   (`Chinelas`, `Sandalias de cuero`, `Deportivas`, `Urbanas`, `Botas de lluvia`, `Botines`, `Formales`, `Escolares`).
   Tablas `llx_categorie` (con `fk_parent`) y `llx_categorie_product`.
2. **Plata:** `silver.usp_cargar_plata` usa el árbol de categorías (`fk_parent`) para dejar en `silver.producto`
   tres columnas: `linea`, `familia` y `categoria`.
3. **Oro:** `gold.dim_producto` guarda los tres niveles como columnas (jerarquía **aplanada**).
   La dimensión es SCD tipo 2, así que si un producto cambia de familia o categoría se conserva el historial.
4. **Power BI:** jerarquía `Jerarquía de categorías` = `linea` → `familia` → `categoria` en `dim_producto`.
   Página **3 Productos (consigna)**:
   - gráfico de columnas *Ventas y compras por jerarquía* con obtener detalles (↓) y subir (↑);
   - matriz *Detalle por línea, familia y categoría* expandida en los tres niveles.

## Por qué jerarquía aplanada y no copo de nieve
| Criterio | Aplanada (elegida) | Copo de nieve |
|---|---|---|
| Relaciones en el modelo | 1 (hecho → dim_producto) | 3 (producto → categoría → familia → línea) |
| Rendimiento en Power BI | Mejor: menos uniones | Más uniones en cada consulta |
| Recomendación de Microsoft | Esquema estrella | Se desaconseja en modelos tabulares |
| Historial (SCD2) | Se versiona junto con el producto | Requiere versionar varias tablas |
| Profundidad del árbol | Fija (3 niveles), conocida | Útil si la profundidad es variable |

Como el árbol tiene una profundidad fija de 3 niveles y pocas categorías, la jerarquía aplanada es más simple
y rápida, y mantiene el modelo como estrella.

## Cómo se comprueba
- Power BI, página 3: activar ↓, hacer clic en **Calzado** → 4 familias; clic en **Sandalias** → Chinelas y Sandalias de cuero.
- SQL: consulta **C4** de `sql/06_consultas/01_consultas.sql` (ROLLUP por línea, familia y categoría).
- Totales: Calzado 26.858.229 Bs = suma de las 4 familias = suma de las 8 categorías.
