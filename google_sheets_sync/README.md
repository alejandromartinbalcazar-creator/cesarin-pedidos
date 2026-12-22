# Sincronización de Cesarín Pedidos con Google Sheets

Este script copia los pedidos de Cloud Firestore al archivo de Google Sheets de
Gerencia. Crea y actualiza cuatro pestañas:

- `Pedidos`: una fila por pedido.
- `Detalle de productos`: una fila por producto de cada pedido, adecuada para
  tablas dinámicas.
- `Sincronización`: historial de ejecuciones y errores.
- `Demanda no atendida`: productos que los clientes solicitaron pero no se
  pudieron atender, registrados exclusivamente por Gerencia.

## Estado actual

- Instalado el 26 de julio de 2026 con la cuenta de Gerencia.
- Proyecto: `Sincronización Cesarín Pedidos`.
- ID de Apps Script:
  `10aVVBY8gExeIEK2jRQ4a-FJkbMnkKUKctP6244AxS3sk1DI5_KNnHxWQ`.
- Activador: `sincronizarPedidos`, basado en tiempo, cada hora.
- La primera sincronización completa y una sincronización incremental fueron
  ejecutadas correctamente.

Cada hora se consultan solamente los pedidos nuevos o modificados. Una vez al
día se realiza una revisión completa para reflejar también las eliminaciones.
La pestaña `Demanda no atendida` se reconstruye por completo cada hora: son
pocos registros y así también refleja eliminaciones o correcciones de Gerencia.

## Columnas de `Demanda no atendida`

- ID del registro y fecha/hora en que se anotó.
- Fecha de atención, producto, categoría y cantidad solicitada.
- Precio estimado y valor potencial no atendido (cantidad × precio).
- Nota opcional y la persona de Gerencia que hizo el registro.

Esta información no modifica las ventas, los pedidos ni las tablas dinámicas
que ya usan `Pedidos` y `Detalle de productos`.

## Instalación

1. Abre el archivo de Google Sheets de Cesarín.
2. Entra a **Extensiones > Apps Script**.
3. Reemplaza el contenido de `Code.gs` por el archivo `Code.gs` de esta carpeta.
4. En **Configuración del proyecto**, activa **Mostrar el archivo de manifiesto
   appsscript.json en el editor**.
5. Reemplaza el manifiesto por el archivo `appsscript.json` de esta carpeta.
6. Guarda el proyecto.
7. Selecciona la función `sincronizarPedidos` y presiona **Ejecutar** una vez.
   Esto crea de inmediato la pestaña `Demanda no atendida` y conserva el
   activador horario existente.
8. Si Google solicita autorización adicional, autoriza el script usando
   `alejandromartinbalcazar@gmail.com`.

No hace falta volver a ejecutar `instalarSincronizacionCadaHora`: hacerlo
también funciona, pero elimina y vuelve a crear el mismo activador horario.
