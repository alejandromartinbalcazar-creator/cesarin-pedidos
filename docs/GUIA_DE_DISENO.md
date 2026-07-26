# Guía de diseño de Cesarín Pedidos

Versión inicial: 26 de julio de 2026

## 1. Objetivo

Cesarín Pedidos es una herramienta operativa para meseros, cocina y gerencia. El
diseño debe sentirse cálido y propio del restaurante, pero ante todo debe ser
rápido, legible y difícil de usar por error.

La referencia visual compartida se adapta de esta manera:

- marrón espresso para cabeceras, navegación y elementos de identidad;
- naranja dorado para la acción principal de cada pantalla;
- crema cálido para el fondo;
- tarjetas marfil para separar información sin recargar la pantalla;
- bordes redondeados y sombras suaves;
- fotografías reales de los productos, sin convertir la aplicación en una
  tienda ni alterar el flujo operativo actual.

## 2. Principios

1. **Una acción principal por pantalla.** Guardar, cobrar o marcar como listo
   debe destacar claramente; las acciones peligrosas se mantienen dentro de
   menús y siempre piden confirmación.
2. **Lectura cómoda por defecto.** El modo grande sigue siendo el predeterminado
   para el personal. El modo normal es una preferencia opcional.
3. **Tocar sin precisión extrema.** Los controles frecuentes tendrán un área
   táctil mínima de 48 × 48 px lógicos y, cuando haya espacio, 52–56 px.
4. **El color acompaña, no reemplaza.** Todo estado incluye texto o icono además
   del color.
5. **Responsive por espacio disponible.** La interfaz se adapta al ancho real
   mediante `LayoutBuilder` o `MediaQuery`, no por el nombre del dispositivo.
6. **La información escrita sigue siendo texto.** No se incrustan precios,
   nombres ni estados dentro de imágenes.
7. **La lógica funcional no cambia durante el rediseño.** Cada grupo de
   pantallas se prueba antes de continuar con el siguiente.

## 3. Paleta de marca

| Uso | Nombre | Color |
| --- | --- | --- |
| Cabeceras y navegación | Espresso | `#32170F` |
| Texto principal | Tinta cacao | `#2A1B16` |
| Acción principal | Dorado Cesarín | `#FFB321` |
| Acción secundaria | Terracota | `#A4472A` |
| Fondo general | Crema cálido | `#FFF8EF` |
| Tarjetas | Marfil | `#FFFCF7` |
| Superficie destacada | Durazno suave | `#FFF0E3` |
| Bordes | Canela clara | `#D8BDA5` |
| Éxito / listo | Verde cocina | `#2F6D48` |
| Advertencia / pendiente | Ámbar tostado | `#B86012` |
| Error / borrar | Rojo ladrillo | `#9E3431` |
| Información | Azul petróleo | `#356A80` |

Reglas:

- sobre Espresso se usa texto blanco o crema;
- sobre Dorado Cesarín se usa Tinta cacao, no texto blanco;
- el naranja no se usa para párrafos ni información de poco contraste;
- los estados conservan siempre un icono y una etiqueta visible.

## 4. Tipografía

La interfaz funcional usa una tipografía sans serif de alta legibilidad. El
estilo manuscrito del logotipo se reserva para la marca, no para botones,
precios ni instrucciones.

Escala base antes de aplicar la preferencia de texto:

| Estilo | Tamaño | Uso |
| --- | ---: | --- |
| Encabezado principal | 28–32 | Título de sección o bienvenida |
| Título de pantalla | 22–24 | App bar y bloques principales |
| Título de tarjeta | 18–20 | Productos, mesas y pedidos |
| Cuerpo principal | 17–18 | Datos que se consultan con frecuencia |
| Etiqueta de control | 16–17 | Botones, filtros y estados |
| Información secundaria | 14–15 | Fecha, auditoría y ayudas |
| Versión | 12 | Solo información técnica al pie |

El modo grande multiplica la escala por `1.15`. Todos los componentes deben
seguir funcionando con ampliación del navegador de hasta 200 %, sin recortar
texto, cantidades ni botones.

## 5. Espaciado, bordes y elevación

- Escala de espacios: `4, 8, 12, 16, 24, 32`.
- Margen de página: 12 px en móvil, 20 px en tablet y 24 px en escritorio.
- Separación entre tarjetas: 12 px.
- Radio pequeño: 12 px.
- Radio de tarjeta: 18 px.
- Radio destacado: 24 px.
- Los botones de mesa son cuadrados con esquinas redondeadas.
- Las sombras son discretas; una tarjeta no debe parecer flotante si no se
  puede pulsar.

## 6. Comportamiento responsive

| Ancho disponible | Modo | Comportamiento |
| --- | --- | --- |
| Menos de 600 px | Compacto | Una columna; acciones principales al ancho; cuadrícula de mesas 2 o 3 columnas según legibilidad |
| 600–959 px | Medio | Dos columnas de contenido o 4 mesas por fila; panel centrado |
| 960 px o más | Expandido | Contenido con ancho máximo; 2–3 paneles sin estirar tarjetas de lado a lado |

Reglas:

- el contenido operativo tendrá un ancho máximo aproximado de 1 200 px;
- no se fija la altura de una tarjeta que contenga texto variable;
- se prefieren `Wrap`, `Expanded` y `Flexible` para evitar desbordes;
- los controles de cantidad reservan espacio para al menos tres dígitos;
- al aumentar el texto, las filas pueden transformarse en bloques verticales;
- se conserva el estado del pedido al cambiar tamaño u orientación.

## 7. Componentes principales

### Cabecera

- fondo Espresso;
- título e iconos en crema;
- máximo dos acciones frecuentes visibles;
- acciones secundarias dentro del menú de tres puntos;
- la mesa o modalidad del pedido aparece como una etiqueta en la cabecera.

### Tarjeta de rol

- icono grande dentro de una superficie dorada suave;
- título de 20 px o más;
- descripción corta;
- toda la tarjeta es pulsable y tiene estado de foco.

### Selector de mesa

- botones cuadrados, esquinas de 20–24 px y texto grande;
- número de mesa como información dominante;
- “Para llevar” y “Delivery” son botones rectangulares separados porque son
  modalidades, no mesas.

### Tarjeta de producto

- foto cuadrada o 4:3 cuando esté disponible;
- nombre oscuro y seminegrita;
- descripción en un máximo de dos o tres líneas;
- precio visible;
- botones `−` y `+` de al menos 48 px;
- campo de cantidad con espacio suficiente para `999`;
- en pantallas angostas, los controles pueden bajar a una segunda fila.

### Pedido

- ubicación o modalidad como título;
- total y estado visibles sin entrar al detalle;
- reloj visible si está programado;
- creador, hora y responsable de cobro como información secundaria;
- estados cerrados usan menor énfasis, pero mantienen contraste legible.

### Estados

- Pendiente: reloj + ámbar.
- En preparación: olla/cocina + terracota.
- Listo: check + verde.
- Cerrado: check doble o recibo + gris cacao.
- Programado: calendario/reloj + azul petróleo.
- Marcado para borrar: papelera + rojo ladrillo.

## 8. Fotografías de productos

- usar originales sin texto, precios, marcos ni capturas del navegador;
- mantener el mismo encuadre y relación de aspecto;
- fondo limpio y luz cálida, pero colores reales;
- exportar en WebP o JPEG optimizado, normalmente entre 600 y 900 px;
- conservar una versión neutral sin fotografía para productos personalizados;
- añadir una descripción semántica breve para accesibilidad.

Las capturas del menú sirven como referencia para identificar cada plato. Para
la aplicación conviene solicitar los archivos originales de cada foto; así se
evitan barras del navegador, tipografía incrustada y recortes inconsistentes.

## 9. Aplicación por etapas

1. **Base:** colores, tipografía, botones, tarjetas, espaciado y responsive.
2. **Flujo principal:** elección de rol, mesa, productos y detalle del pedido.
3. **Operación:** listas de mesero y cocina, estados y pedidos programados.
4. **Gerencia:** métricas, calendario, mapa de calor y solicitudes.
5. **Fotografías:** integrar imágenes originales y optimizarlas.
6. **Pulido:** estados de carga, vacío, error, foco, animaciones y revisión en
   celular, tablet y escritorio.

## 10. Control de cambios

- `main` conserva la versión estable.
- La etiqueta `cesarin-v0.6.15-estable` identifica exactamente la app antes del
  rediseño.
- El trabajo visual se realiza en `redesign/cesarin-v1`.
- Cada etapa se guarda en un commit independiente.
- El rediseño solo se integra a `main` después de ser aprobado.

Fuentes de referencia:

- Flutter, buenas prácticas adaptativas:
  https://docs.flutter.dev/ui/adaptive-responsive/best-practices
- WCAG 2.2, contraste y ampliación de texto:
  https://www.w3.org/TR/WCAG22/
- WCAG 2.2, tamaño mínimo de objetivos:
  https://www.w3.org/WAI/WCAG22/Understanding/target-size-minimum
- Android, objetivos táctiles:
  https://developer.android.com/guide/topics/ui/accessibility/views/apps-views
