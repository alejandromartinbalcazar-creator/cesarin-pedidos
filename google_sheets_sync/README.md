# Sincronización de Cesarín Pedidos con Google Sheets

Este script copia los pedidos de Cloud Firestore al archivo de Google Sheets de
Gerencia. Crea y actualiza tres pestañas:

- `Pedidos`: una fila por pedido.
- `Detalle de productos`: una fila por producto de cada pedido, adecuada para
  tablas dinámicas.
- `Sincronización`: historial de ejecuciones y errores.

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

## Instalación

1. Abre el archivo de Google Sheets de Cesarín.
2. Entra a **Extensiones > Apps Script**.
3. Reemplaza el contenido de `Code.gs` por el archivo `Code.gs` de esta carpeta.
4. En **Configuración del proyecto**, activa **Mostrar el archivo de manifiesto
   appsscript.json en el editor**.
5. Reemplaza el manifiesto por el archivo `appsscript.json` de esta carpeta.
6. Guarda el proyecto.
7. Selecciona la función `instalarSincronizacionCadaHora` y presiona
   **Ejecutar**.
8. Autoriza el script usando `alejandromartinbalcazar@gmail.com`.

La función realiza una primera sincronización inmediatamente y crea un
activador que vuelve a ejecutarla aproximadamente cada hora.
