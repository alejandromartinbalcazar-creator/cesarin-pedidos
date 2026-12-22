const { onDocumentUpdated } = require('firebase-functions/v2/firestore');
const { defineString } = require('firebase-functions/params');
const admin = require('firebase-admin');
const { google } = require('googleapis');

admin.initializeApp();

// Firebase pide este parámetro durante el primer despliegue de las funciones.
const spreadsheetId = defineString('SHEETS_SPREADSHEET_ID');

exports.exportClosedOrderToSheets = onDocumentUpdated('orders/{orderId}', async (event) => {
  const before = event.data.before.data();
  const after = event.data.after.data();
  if (before.status === 'closed' || after.status !== 'closed' || after.sheetExportedAt) return;

  const auth = new google.auth.GoogleAuth({ scopes: ['https://www.googleapis.com/auth/spreadsheets'] });
  const sheets = google.sheets({ version: 'v4', auth });
  const closedAt = after.closedAt?.toDate?.() || new Date();
  const rows = (after.items || []).map((item) => [
    closedAt.toLocaleString('es-PE', { timeZone: 'America/Lima' }),
    event.params.orderId,
    after.tableNumber,
    after.waiterName,
    item.name,
    item.quantity,
    item.unitPrice,
    item.subtotal,
    after.total,
    after.paymentMethod || '',
    after.notes || '',
    item.productId || '',
  ]);
  if (rows.length) {
    await sheets.spreadsheets.values.append({
      spreadsheetId: spreadsheetId.value(),
      range: 'Ventas!A:L',
      valueInputOption: 'USER_ENTERED',
      requestBody: { values: rows },
    });
  }
  await event.data.after.ref.update({ sheetExportedAt: admin.firestore.FieldValue.serverTimestamp() });
});
