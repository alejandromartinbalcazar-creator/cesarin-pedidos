const CESARIN_CONFIG = Object.freeze({
  projectId: 'cesarin-pedidos',
  databaseId: '(default)',
  collectionId: 'orders',
  demandCollectionId: 'unmetDemand',
  spreadsheetId: '1asP1lHkTWa24-RdbUDogZa82-qvco9A091DVP2p1AZ4',
  timeZone: 'America/Lima',
  ordersSheet: 'Pedidos',
  itemsSheet: 'Detalle de productos',
  demandSheet: 'Demanda no atendida',
  logSheet: 'Sincronización',
});

function onOpen() {
  SpreadsheetApp.getUi()
    .createMenu('Cesarín')
    .addItem('Sincronizar ahora', 'sincronizarPedidos')
    .addItem('Instalar sincronización cada hora', 'instalarSincronizacionCadaHora')
    .addToUi();
}

function instalarSincronizacionCadaHora() {
  ScriptApp.requireAllScopes(ScriptApp.AuthMode.FULL);

  ScriptApp.getProjectTriggers()
    .filter((trigger) => trigger.getHandlerFunction() === 'sincronizarPedidos')
    .forEach((trigger) => ScriptApp.deleteTrigger(trigger));

  ScriptApp.newTrigger('sincronizarPedidos')
    .timeBased()
    .everyHours(1)
    .create();

  sincronizarPedidos();
  const activeSpreadsheet = SpreadsheetApp.getActive();
  if (activeSpreadsheet) {
    activeSpreadsheet.toast(
      'La información se actualizará aproximadamente cada hora.',
      'Cesarín Pedidos',
      8
    );
  }
}

function sincronizarPedidos() {
  const lock = LockService.getScriptLock();
  if (!lock.tryLock(30000)) {
    return;
  }

  let spreadsheet;
  try {
    const syncStartedAt = new Date();
    const properties = PropertiesService.getScriptProperties();
    const lastSyncText = properties.getProperty('CESARIN_LAST_SYNC');
    const today = Utilities.formatDate(
      syncStartedAt,
      CESARIN_CONFIG.timeZone,
      'yyyy-MM-dd'
    );
    const mustRunFullSync =
      !lastSyncText ||
      properties.getProperty('CESARIN_LAST_FULL_SYNC') !== today;

    spreadsheet = SpreadsheetApp.openById(CESARIN_CONFIG.spreadsheetId);
    spreadsheet.setSpreadsheetTimeZone(CESARIN_CONFIG.timeZone);

    const orders = mustRunFullSync
      ? obtenerTodosLosPedidos_()
      : obtenerPedidosActualizadosDesde_(new Date(lastSyncText));
    orders.sort(
      (left, right) =>
        fechaEnMilisegundos_(right.createdAt) -
        fechaEnMilisegundos_(left.createdAt)
    );

    const orderRows = crearFilasDePedidos_(orders);
    const itemRows = crearFilasDeDetalle_(orders);
    // La demanda no atendida tiene pocos registros y puede eliminarse o
    // corregirse desde Gerencia. Por eso se vuelve a leer completa en cada
    // ejecución: así la hoja siempre representa el estado real de Firebase.
    const demand = obtenerTodosLosDocumentos_(
      CESARIN_CONFIG.demandCollectionId
    );
    demand.sort(
      (left, right) =>
        fechaEnMilisegundos_(right.createdAt) -
        fechaEnMilisegundos_(left.createdAt)
    );
    const demandRows = crearFilasDeDemanda_(demand);

    if (mustRunFullSync) {
      escribirTabla_(
        spreadsheet,
        CESARIN_CONFIG.ordersSheet,
        encabezadosPedidos_(),
        orderRows,
        [2, 3, 4, 5, 22],
        [17]
      );
      escribirTabla_(
        spreadsheet,
        CESARIN_CONFIG.itemsSheet,
        encabezadosDetalle_(),
        itemRows,
        [2, 3, 4],
        [12, 13]
      );
      properties.setProperty('CESARIN_LAST_FULL_SYNC', today);
    } else if (orders.length > 0) {
      actualizarPedidos_(
        spreadsheet,
        orderRows,
        [2, 3, 4, 5, 22],
        [17]
      );
      actualizarDetalle_(
        spreadsheet,
        orders.map((order) => order.id),
        itemRows,
        [2, 3, 4],
        [12, 13]
      );
    }

    escribirTabla_(
      spreadsheet,
      CESARIN_CONFIG.demandSheet,
      encabezadosDemanda_(),
      demandRows,
      [2],
      [6]
    );

    properties.setProperty(
      'CESARIN_LAST_SYNC',
      syncStartedAt.toISOString()
    );
    registrarSincronizacion_(
      spreadsheet,
      mustRunFullSync ? 'Correcta (completa)' : 'Correcta (incremental)',
      orders.length,
      itemRows.length,
      'Demanda no atendida: ' + demandRows.length
    );

    SpreadsheetApp.flush();
  } catch (error) {
    if (!spreadsheet) {
      spreadsheet = SpreadsheetApp.openById(CESARIN_CONFIG.spreadsheetId);
    }
    registrarSincronizacion_(
      spreadsheet,
      'Error',
      '',
      '',
      error && error.message ? error.message : String(error)
    );
    throw error;
  } finally {
    lock.releaseLock();
  }
}

function obtenerTodosLosPedidos_() {
  return obtenerTodosLosDocumentos_(CESARIN_CONFIG.collectionId);
}

function obtenerTodosLosDocumentos_(collectionId) {
  const baseUrl =
    'https://firestore.googleapis.com/v1/projects/' +
    encodeURIComponent(CESARIN_CONFIG.projectId) +
    '/databases/' +
    encodeURIComponent(CESARIN_CONFIG.databaseId) +
    '/documents/' +
    encodeURIComponent(collectionId);

  const token = ScriptApp.getOAuthToken();
  const documents = [];
  let pageToken = '';

  do {
    const url =
      baseUrl +
      '?pageSize=300' +
      (pageToken ? '&pageToken=' + encodeURIComponent(pageToken) : '');

    const response = UrlFetchApp.fetch(url, {
      method: 'get',
      headers: { Authorization: 'Bearer ' + token },
      muteHttpExceptions: true,
    });

    const responseCode = response.getResponseCode();
    const responseText = response.getContentText();
    if (responseCode < 200 || responseCode >= 300) {
      throw new Error(
        'Firestore respondió ' + responseCode + ': ' + responseText
      );
    }

    const payload = JSON.parse(responseText || '{}');
    (payload.documents || []).forEach((document) => {
      documents.push(decodificarDocumento_(document));
    });
    pageToken = payload.nextPageToken || '';
  } while (pageToken);

  return documents;
}

function obtenerPedidosActualizadosDesde_(since) {
  if (!(since instanceof Date) || isNaN(since.getTime())) {
    return obtenerTodosLosPedidos_();
  }

  const url =
    'https://firestore.googleapis.com/v1/projects/' +
    encodeURIComponent(CESARIN_CONFIG.projectId) +
    '/databases/' +
    encodeURIComponent(CESARIN_CONFIG.databaseId) +
    '/documents:runQuery';

  const response = UrlFetchApp.fetch(url, {
    method: 'post',
    contentType: 'application/json',
    headers: {
      Authorization: 'Bearer ' + ScriptApp.getOAuthToken(),
    },
    payload: JSON.stringify({
      structuredQuery: {
        from: [{ collectionId: CESARIN_CONFIG.collectionId }],
        where: {
          fieldFilter: {
            field: { fieldPath: 'updatedAt' },
            op: 'GREATER_THAN_OR_EQUAL',
            value: { timestampValue: since.toISOString() },
          },
        },
        orderBy: [
          {
            field: { fieldPath: 'updatedAt' },
            direction: 'ASCENDING',
          },
        ],
      },
    }),
    muteHttpExceptions: true,
  });

  const responseCode = response.getResponseCode();
  const responseText = response.getContentText();
  if (responseCode < 200 || responseCode >= 300) {
    throw new Error(
      'Firestore respondió ' + responseCode + ': ' + responseText
    );
  }

  return (JSON.parse(responseText || '[]') || [])
    .filter((result) => result.document)
    .map((result) => decodificarDocumento_(result.document));
}

function decodificarDocumento_(document) {
  const parts = document.name.split('/');
  return Object.assign(
    { id: decodeURIComponent(parts[parts.length - 1]) },
    decodificarCampos_(document.fields || {})
  );
}

function decodificarCampos_(fields) {
  const result = {};
  Object.keys(fields).forEach((key) => {
    result[key] = decodificarValor_(fields[key]);
  });
  return result;
}

function decodificarValor_(value) {
  if (Object.prototype.hasOwnProperty.call(value, 'nullValue')) return null;
  if (Object.prototype.hasOwnProperty.call(value, 'stringValue')) {
    return value.stringValue;
  }
  if (Object.prototype.hasOwnProperty.call(value, 'integerValue')) {
    return Number(value.integerValue);
  }
  if (Object.prototype.hasOwnProperty.call(value, 'doubleValue')) {
    return Number(value.doubleValue);
  }
  if (Object.prototype.hasOwnProperty.call(value, 'booleanValue')) {
    return value.booleanValue;
  }
  if (Object.prototype.hasOwnProperty.call(value, 'timestampValue')) {
    return new Date(value.timestampValue);
  }
  if (Object.prototype.hasOwnProperty.call(value, 'arrayValue')) {
    return (value.arrayValue.values || []).map(decodificarValor_);
  }
  if (Object.prototype.hasOwnProperty.call(value, 'mapValue')) {
    return decodificarCampos_(value.mapValue.fields || {});
  }
  if (Object.prototype.hasOwnProperty.call(value, 'referenceValue')) {
    return value.referenceValue;
  }
  if (Object.prototype.hasOwnProperty.call(value, 'geoPointValue')) {
    return (
      value.geoPointValue.latitude + ', ' + value.geoPointValue.longitude
    );
  }
  return '';
}

function encabezadosPedidos_() {
  return [
    'ID pedido',
    'Fecha de creación',
    'Fecha programada',
    'Fecha de cobro',
    'Fecha de pedido listo',
    'Estado del pedido',
    'Estado de cocina',
    'Modalidad',
    'Mesa o tipo',
    'Cliente',
    'Dirección',
    'Creado por',
    'Cobrado por',
    'Método de pago',
    'Cantidad de productos',
    'Cantidad de unidades',
    'Total S/',
    'Notas',
    'Programado',
    'Marcado para borrar',
    'Marcado por',
    'Última actualización',
  ];
}

function crearFilasDePedidos_(orders) {
  return orders.map((order) => {
    const items = Array.isArray(order.items) ? order.items : [];
    const units = items.reduce(
      (total, item) => total + numero_(item.quantity),
      0
    );
    return [
      order.id || '',
      fecha_(order.createdAt),
      fecha_(order.scheduledFor),
      fecha_(order.closedAt),
      fecha_(order.readyAt),
      estadoPedido_(order.status),
      estadoCocina_(order.kitchenStatus),
      modalidad_(order),
      ubicacion_(order),
      order.customerName || order.scheduledName || '',
      order.customerAddress || '',
      order.createdBy || order.waiterName || '',
      order.chargedBy || '',
      order.paymentMethod || '',
      items.length,
      units,
      numero_(order.total),
      order.notes || '',
      order.scheduledFor ? 'Sí' : 'No',
      order.deleteRequested === true ? 'Sí' : 'No',
      order.deleteRequestedBy || '',
      fecha_(order.updatedAt),
    ];
  });
}

function encabezadosDetalle_() {
  return [
    'ID pedido',
    'Fecha de venta',
    'Fecha de creación',
    'Fecha programada',
    'Estado del pedido',
    'Modalidad',
    'Mesa o tipo',
    'Cliente',
    'Producto',
    'Categoría',
    'Cantidad',
    'Precio unitario S/',
    'Subtotal S/',
    'Método de pago',
    'Creado por',
    'Cobrado por',
  ];
}

function crearFilasDeDetalle_(orders) {
  const rows = [];
  orders.forEach((order) => {
    const items = Array.isArray(order.items) ? order.items : [];
    items.forEach((item) => {
      const quantity = numero_(item.quantity);
      const unitPrice = numero_(item.unitPrice);
      rows.push([
        order.id || '',
        fecha_(order.closedAt),
        fecha_(order.createdAt),
        fecha_(order.scheduledFor),
        estadoPedido_(order.status),
        modalidad_(order),
        ubicacion_(order),
        order.customerName || order.scheduledName || '',
        item.name || '',
        item.category || '',
        quantity,
        unitPrice,
        item.subtotal == null
          ? quantity * unitPrice
          : numero_(item.subtotal),
        order.paymentMethod || '',
        order.createdBy || order.waiterName || '',
        order.chargedBy || '',
      ]);
    });
  });
  return rows;
}

function encabezadosDemanda_() {
  return [
    'ID registro',
    'Fecha y hora',
    'Fecha de atención',
    'Producto solicitado',
    'Categoría',
    'Precio estimado unitario S/',
    'Cantidad solicitada',
    'Valor potencial no atendido S/',
    'Nota',
    'Registrado por',
  ];
}

function crearFilasDeDemanda_(entries) {
  return entries.map((entry) => {
    const quantity = numero_(entry.quantity);
    const unitPrice = numero_(entry.estimatedUnitPrice);
    return [
      entry.id || '',
      fecha_(entry.createdAt),
      entry.dayKey || '',
      entry.productName || '',
      entry.category || '',
      unitPrice,
      quantity,
      quantity * unitPrice,
      entry.note || '',
      entry.createdBy || '',
    ];
  });
}

function escribirTabla_(
  spreadsheet,
  sheetName,
  headers,
  rows,
  dateColumns,
  currencyColumns
) {
  let sheet = spreadsheet.getSheetByName(sheetName);
  if (!sheet) {
    sheet = spreadsheet.insertSheet(sheetName);
  }

  const existingFilter = sheet.getFilter();
  if (existingFilter) {
    existingFilter.remove();
  }
  sheet.clearContents();

  const values = [headers].concat(rows);
  sheet.getRange(1, 1, values.length, headers.length).setValues(values);
  formatearTabla_(sheet, headers, rows.length, dateColumns, currencyColumns);
}

function actualizarPedidos_(
  spreadsheet,
  rows,
  dateColumns,
  currencyColumns
) {
  const headers = encabezadosPedidos_();
  let sheet = spreadsheet.getSheetByName(CESARIN_CONFIG.ordersSheet);
  if (!sheet || sheet.getLastRow() === 0) {
    escribirTabla_(
      spreadsheet,
      CESARIN_CONFIG.ordersSheet,
      headers,
      rows,
      dateColumns,
      currencyColumns
    );
    return;
  }

  quitarFiltro_(sheet);
  const idToRow = {};
  if (sheet.getLastRow() > 1) {
    sheet
      .getRange(2, 1, sheet.getLastRow() - 1, 1)
      .getValues()
      .forEach((value, index) => {
        idToRow[String(value[0])] = index + 2;
      });
  }

  const newRows = [];
  rows.forEach((row) => {
    const existingRow = idToRow[String(row[0])];
    if (existingRow) {
      sheet.getRange(existingRow, 1, 1, headers.length).setValues([row]);
    } else {
      newRows.push(row);
    }
  });

  if (newRows.length > 0) {
    sheet
      .getRange(sheet.getLastRow() + 1, 1, newRows.length, headers.length)
      .setValues(newRows);
  }

  formatearTabla_(
    sheet,
    headers,
    Math.max(0, sheet.getLastRow() - 1),
    dateColumns,
    currencyColumns
  );
}

function actualizarDetalle_(
  spreadsheet,
  changedOrderIds,
  rows,
  dateColumns,
  currencyColumns
) {
  const headers = encabezadosDetalle_();
  let sheet = spreadsheet.getSheetByName(CESARIN_CONFIG.itemsSheet);
  if (!sheet || sheet.getLastRow() === 0) {
    escribirTabla_(
      spreadsheet,
      CESARIN_CONFIG.itemsSheet,
      headers,
      rows,
      dateColumns,
      currencyColumns
    );
    return;
  }

  quitarFiltro_(sheet);
  const changed = {};
  changedOrderIds.forEach((id) => {
    changed[String(id)] = true;
  });

  if (sheet.getLastRow() > 1) {
    const existingIds = sheet
      .getRange(2, 1, sheet.getLastRow() - 1, 1)
      .getValues();
    for (let index = existingIds.length - 1; index >= 0; index--) {
      if (changed[String(existingIds[index][0])]) {
        sheet.deleteRow(index + 2);
      }
    }
  }

  if (rows.length > 0) {
    sheet
      .getRange(sheet.getLastRow() + 1, 1, rows.length, headers.length)
      .setValues(rows);
  }

  formatearTabla_(
    sheet,
    headers,
    Math.max(0, sheet.getLastRow() - 1),
    dateColumns,
    currencyColumns
  );
}

function quitarFiltro_(sheet) {
  const filter = sheet.getFilter();
  if (filter) {
    filter.remove();
  }
}

function formatearTabla_(
  sheet,
  headers,
  rowCount,
  dateColumns,
  currencyColumns
) {
  sheet.setFrozenRows(1);

  const headerRange = sheet.getRange(1, 1, 1, headers.length);
  headerRange
    .setFontWeight('bold')
    .setFontColor('#ffffff')
    .setBackground('#9a3412')
    .setHorizontalAlignment('center');

  if (rowCount > 0) {
    sheet
      .getRange(1, 1, rowCount + 1, headers.length)
      .createFilter();
    dateColumns.forEach((column) => {
      sheet
        .getRange(2, column, rowCount, 1)
        .setNumberFormat('dd/mm/yyyy hh:mm');
    });
    currencyColumns.forEach((column) => {
      sheet
        .getRange(2, column, rowCount, 1)
        .setNumberFormat('"S/ " #,##0.00');
    });
  }

  sheet.autoResizeColumns(1, headers.length);
  sheet.setColumnWidth(1, 190);
}

function registrarSincronizacion_(
  spreadsheet,
  status,
  orderCount,
  itemCount,
  message
) {
  let sheet = spreadsheet.getSheetByName(CESARIN_CONFIG.logSheet);
  if (!sheet) {
    sheet = spreadsheet.insertSheet(CESARIN_CONFIG.logSheet);
    sheet.appendRow([
      'Fecha y hora',
      'Estado',
      'Pedidos',
      'Líneas de producto',
      'Detalle',
    ]);
    sheet.setFrozenRows(1);
    sheet
      .getRange(1, 1, 1, 5)
      .setFontWeight('bold')
      .setFontColor('#ffffff')
      .setBackground('#9a3412');
  }

  sheet.appendRow([
    new Date(),
    status,
    orderCount,
    itemCount,
    message,
  ]);
  sheet
    .getRange(sheet.getLastRow(), 1)
    .setNumberFormat('dd/mm/yyyy hh:mm:ss');
  sheet.autoResizeColumns(1, 5);
}

function fecha_(value) {
  return value instanceof Date && !isNaN(value.getTime()) ? value : '';
}

function fechaEnMilisegundos_(value) {
  const date = fecha_(value);
  return date === '' ? 0 : date.getTime();
}

function numero_(value) {
  const number = Number(value);
  return isFinite(number) ? number : 0;
}

function ubicacion_(order) {
  if (order.tableLabel) return String(order.tableLabel);
  if (order.tableNumber != null) return 'Mesa ' + order.tableNumber;
  return 'Sin ubicación';
}

function modalidad_(order) {
  const location = ubicacion_(order);
  if (/^Mesa\s+\d+/i.test(location)) return 'Mesa';
  if (/delivery/i.test(location)) return 'Delivery';
  if (/llevar/i.test(location)) return 'Para llevar';
  return location;
}

function estadoPedido_(status) {
  if (status === 'closed') return 'Cerrado';
  if (status === 'open') return 'Abierto';
  if (status === 'scheduled') return 'Programado';
  return status || 'Sin estado';
}

function estadoCocina_(status) {
  if (status === 'pending') return 'Pendiente';
  if (status === 'preparing') return 'En preparación';
  if (status === 'ready') return 'Listo';
  return status || 'Sin estado';
}
