# Cesarín Pedidos

Aplicación Android para tomar pedidos por mesa, enviarlos a cocina en tiempo real y conservar las ventas cerradas para análisis en Google Sheets.

## Diseño elegido

- **Mesero:** selecciona o crea su nombre, abre una mesa, ajusta cantidades con `−` y `+`, añade notas y envía el pedido.
- **Cocina:** ve al instante los pedidos abiertos, los pasa por *Pendiente*, *En preparación* y *Listo*.
- **Gerencia:** visualiza ventas, pedidos abiertos y cierres; es el único rol que gestiona usuarios y puede cerrar pedidos.
- **Firebase Firestore:** fuente de verdad y sincronización en tiempo real entre todos los teléfonos.
- **Google Sheets:** destino de análisis. Una función en Firebase añade una fila al cerrar un pedido. Sheets no se usa para coordinar cocina, ya que no es adecuado para actualizaciones inmediatas.

La moneda se muestra como soles (`S/`). El catálogo inicial ya está incluido en `lib/catalog.dart`.

## Estructura de datos

```
users/{uid}
  name, role (waiter|kitchen|manager), active

orders/{orderId}
  tableNumber, waiterName, status (open|closed), paymentMethod, notes
  kitchenStatus (pending|preparing|ready)
  createdAt, closedAt, total, items[]
```

Cada elemento de `items` conserva nombre, precio y cantidad al momento de la venta, por lo que cambiar precios futuros no altera los registros anteriores.

## Preparación necesaria antes de publicar

1. Instalar Flutter y Android Studio en el equipo de desarrollo. Luego ejecutar `flutter create --project-name cesarin_pedidos .` en esta carpeta para generar los archivos nativos de Android sin reemplazar el código de `lib/`.
2. Crear un proyecto de Firebase y habilitar **Cloud Firestore** y **Authentication** con el proveedor *Anonymous* durante el MVP.
3. Registrar la aplicación Android, descargar `google-services.json` y colocarlo en `android/app/`.
4. Aplicar las reglas incluidas en `firebase/firestore.rules`.
5. Al desplegar las funciones, indicar el ID de la hoja cuando Firebase solicite el parámetro `SHEETS_SPREADSHEET_ID`. Compartir esa hoja con la cuenta de servicio que ejecuta las funciones, con permiso de edición.

## Hoja de cálculo propuesta

Una hoja llamada `Ventas` con estas columnas:

`Fecha y hora | Pedido | Mesa | Mesero | Producto | Cantidad | Precio unitario | Importe | Total pedido | Pago | Notas`

La función añade una fila por producto cuando la gerente cierra un pedido. Esto permite hacer tablas dinámicas por día, producto, mesero y método de pago.

## Decisiones pendientes para la puesta en marcha

- La gerente debe definir un PIN inicial y crear/autorizar los usuarios de cocina y gerencia. La selección de roles presente en este primer prototipo es deliberadamente visible para poder probar los tres flujos; debe cerrarse con esa autorización antes del uso real.
- Se requiere crear el proyecto de Firebase y la hoja en la cuenta Google que será propietaria de los datos. No compartas contraseñas: bastará iniciar sesión en ese proyecto durante la configuración.
