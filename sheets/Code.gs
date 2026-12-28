// Standalone Google Apps Script. Set SHEET_ID in Project Settings.
// Firestore is read only. The exact project ID comes from Android google-services.json.
const PROJECT = 'mikheal-events';
const ROOT = 'projects/' + PROJECT + '/databases/(default)/documents';
const PAGE = 100;
const BUDGET_MS = 240000;
const COLLECTIONS = ['bills', 'customers', 'payments'];

// Preserve the previous export's leading columns for in-place upgrades.
const TABLES = {
  bills: ['Bills', 13, 'id number date event customerId name total discount received due status cancelled updatedAt phone method subtotal lastPaymentId createdAt version'],
  lines: ['Bill Items', 8, 'id billId name qty rate amount cancelled removed itemId unit lineNumber updatedAt'],
  payments: ['Payments', 7, 'id billId date amount method admin updatedAt createdAt cancelled version'],
  customers: ['Customers', 5, 'id name phone archived updatedAt createdAt version']
};

function initialSync() { return runExport_(true); }
function incrementalSync() { return runExport_(false); }

// Replaces only this integration's triggers, including the previous 15-minute version.
function installTrigger() {
  const id = destination_();
  checkPrivate_(id);
  const lock = LockService.getScriptLock();
  lock.waitLock(10000);
  try {
    const old = triggers_();
    ScriptApp.newTrigger('incrementalSync').timeBased().everyMinutes(5).create();
    old.forEach(t => ScriptApp.deleteTrigger(t));
    console.log('Installed incrementalSync every five minutes.');
  } finally { lock.releaseLock(); }
}
function triggers_() {
  return ScriptApp.getProjectTriggers().filter(t =>
    ['syncBilling', 'incrementalSync'].includes(t.getHandlerFunction()));
}
function removeTrigger() {
  triggers_().forEach(t => ScriptApp.deleteTrigger(t));
}
function syncStatus() {
  const state = PropertiesService.getScriptProperties().getProperty(prefix_(destination_()) + 'status');
  console.log(state || 'No completed execution.');
  console.log('Export triggers owned by this account: ' + triggers_().length);
}

function destination_() {
  const props = PropertiesService.getScriptProperties();
  const id = (props.getProperty('SHEET_ID') || '').trim();
  if (!/^[a-zA-Z0-9_-]{15,}$/.test(id)) throw Error('Set SHEET_ID to the spreadsheet ID only.');
  const configured = props.getProperty('PROJECT_ID');
  if (configured && configured !== PROJECT) throw Error('Check PROJECT_ID. Expected mikheal-events.');
  return id;
}
function prefix_(id) { return 'export.v2.' + PROJECT + '.' + id + '.'; }

function checkPrivate_(id) {
  const file = api_('Drive', 'https://www.googleapis.com/drive/v3/files/' + id +
    '?supportsAllDrives=true&fields=ownedByMe,shared,driveId,trashed,mimeType');
  if (file.ownedByMe !== true || file.shared !== false || file.driveId || file.trashed ||
      file.mimeType !== 'application/vnd.google-apps.spreadsheet') {
    throw Error('Export blocked. Use an unshared Google Sheet owned by the executing account in My Drive.');
  }
}

// Only fixed Google endpoints are used. Never log request bodies, tokens or response data.
function api_(service, url, payload) {
  for (let attempt = 0; attempt < 5; attempt++) {
    let response;
    const options = {
      method: payload === undefined ? 'get' : 'post',
      headers: {Authorization: 'Bearer ' + ScriptApp.getOAuthToken()},
      followRedirects: false, muteHttpExceptions: true
    };
    if (payload !== undefined) {
      options.contentType = 'application/json';
      options.payload = JSON.stringify(payload);
    }
    try { response = UrlFetchApp.fetch(url, options); } catch (_) { response = null; }
    const code = response ? response.getResponseCode() : 0;
    if (code >= 200 && code < 300) return JSON.parse(response.getContentText() || '{}');
    const retryable = !code || [408, 409, 429, 500, 502, 503, 504].includes(code);
    const reason = service + (code ? ' HTTP ' + code : ' network error');
    if (!retryable || attempt === 4) throw Error(reason + ' after ' + (attempt + 1) + ' attempt(s).');
    console.warn(reason + '. Retrying attempt ' + (attempt + 2));
    Utilities.sleep(1000 * Math.pow(2, attempt) + Math.floor(Math.random() * 750));
  }
}

function page_(collection, cursor) {
  const structuredQuery = {
    from: [{collectionId: collection, allDescendants: collection === 'payments'}],
    orderBy: ['updatedAt', '__name__'].map(fieldPath =>
      ({field: {fieldPath: fieldPath}, direction: 'ASCENDING'})),
    limit: PAGE
  };
  // Preserve the server's complete timestamp, including microseconds, and name tie-breaker.
  if (cursor) structuredQuery.startAt = {values: cursor, before: false};
  const result = api_('Firestore', 'https://firestore.googleapis.com/v1/' + ROOT +
    ':runQuery', {structuredQuery: structuredQuery});
  if (!Array.isArray(result)) throw Error('Unexpected Firestore response.');
  return result.filter(r => r.document).map(r => r.document);
}
function value_(v) {
  if ('integerValue' in v) {
    const n = Number(v.integerValue);
    if (!Number.isSafeInteger(n)) throw Error('Integer exceeds safe range.');
    return n;
  }
  if ('mapValue' in v) return decode_(v.mapValue.fields || {});
  if ('arrayValue' in v) return (v.arrayValue.values || []).map(value_);
  if ('nullValue' in v) return '';
  if ('booleanValue' in v) return v.booleanValue;
  if ('timestampValue' in v) return v.timestampValue;
  if ('stringValue' in v) return v.stringValue;
  return '';
}
function decode_(fields) {
  const row = Object.create(null);
  Object.keys(fields).forEach(k => { row[k] = value_(fields[k]); });
  return row;
}
function childIndex_(byBill, billId, key, row) {
  if (!byBill.has(billId)) byBill.set(billId, new Map());
  byBill.get(billId).set(key, row);
}

function tables_(file) {
  const tables = {};
  const tabs = file.getSheets();
  // Reuse only a completely blank default tab.
  if (tabs.length === 1 && !tabs[0].getLastRow() &&
      !Object.keys(TABLES).some(k => TABLES[k][0] === tabs[0].getName())) {
    tabs[0].setName('Bills');
  }
  Object.keys(TABLES).forEach(key => {
    const [title, oldWidth, fields] = TABLES[key];
    const cols = fields.split(' ');
    const sheet = file.getSheetByName(title) || file.insertSheet(title);
    const last = sheet.getLastRow();
    if (last) {
      const header = sheet.getRange(1, 1, 1, sheet.getLastColumn()).getValues()[0];
      if (![cols.length, oldWidth].includes(header.length) ||
          header.some((v, i) => v !== cols[i])) {
        throw Error('Unexpected headers in ' + title + '. Restore columns or use a fresh sheet.');
      }
    }
    if (!last || sheet.getLastColumn() < cols.length) {
      if (sheet.getMaxColumns() < cols.length) {
        sheet.insertColumnsAfter(sheet.getMaxColumns(), cols.length - sheet.getMaxColumns());
      }
      sheet.getRange(1, 1, 1, cols.length).setValues([cols]).setFontWeight('bold')
        .setFontColor('#ffffff').setBackground('#4e3ee8');
      sheet.setFrozenRows(1);
    }
    const t = {title, sheet, cols, newTab: last === 0, next: Math.max(2, last + 1), ids: new Map(),
      children: new Map(), cancelled: new Map(), dirty: new Map()};
    const child = key === 'lines' || key === 'payments';
    if (last > 1) {
      const ids = sheet.getRange(2, 1, last - 1, child ? 2 : 1).getValues();
      const flags = key === 'bills' ? sheet.getRange(2, cols.indexOf('cancelled') + 1, last - 1, 1).getValues() : null;
      ids.forEach(([raw, parent], i) => {
        const id = String(raw), row = i + 2;
        const unique = key === 'payments' ? parent + '/' + id : id;
        if (!id || (child && !parent) || t.ids.has(unique)) {
          throw Error('Missing or duplicate key in ' + title + ' row ' + row + '.');
        }
        t.ids.set(unique, row);
        if (child) childIndex_(t.children, String(parent), id, row);
        if (flags) t.cancelled.set(id, flags[i][0] === true);
      });
    }
    tables[key] = t;
  });
  SpreadsheetApp.flush();
  return tables;
}

function put_(t, record) {
  const key = t.title === 'Payments' ? record.billId + '/' + record.id : record.id;
  const row = t.ids.get(key) || t.next++;
  t.ids.set(key, row);
  if (record.billId) childIndex_(t.children, record.billId, record.id, row);
  const values = t.cols.map(k => record[k] === undefined || record[k] === null ? '' : record[k]);
  if (values.some(v => typeof v === 'object' || (typeof v === 'number' && !Number.isSafeInteger(v)))) {
    throw Error('Invalid cell in ' + t.title + ' row ' + row + '.');
  }
  t.dirty.set(row, {column: 'A', values: values});
}
function paymentFlag_(payments, billId, cancelled) {
  const rows = payments.children.get(billId);
  if (!rows) return;
  const index = payments.cols.indexOf('cancelled');
  rows.forEach(row => {
    const pending = payments.dirty.get(row);
    if (pending && pending.column === 'A') pending.values[index] = cancelled;
    else payments.dirty.set(row, {column: String.fromCharCode(65 + index), values: [cancelled]});
  });
}
function bill_(tables, r) {
  if (!Array.isArray(r.lines) || !r.lines.length) throw Error('Bill is missing its lines array.');
  r.cancelled = r.cancelled === true;
  let subtotal = 0;
  const current = new Set();
  r.lines.forEach((line, i) => {
    if (!Number.isSafeInteger(line.qty) || line.qty <= 0 || !Number.isSafeInteger(line.rate) || line.rate < 0) {
      throw Error('Invalid bill line quantity or rate.');
    }
    const id = r.id + ':' + i, amount = line.qty * line.rate;
    current.add(id);
    subtotal += amount;
    put_(tables.lines, {
      id, billId: r.id, name: line.name, qty: line.qty, rate: line.rate, amount,
      cancelled: r.cancelled, removed: false, itemId: line.itemId, unit: line.unit,
      lineNumber: i + 1, updatedAt: r.updatedAt
    });
  });
  tables.lines.children.get(r.id).forEach((_, id) => {
    if (!current.has(id)) put_(tables.lines, {
      id, billId: r.id, removed: true, cancelled: r.cancelled, updatedAt: r.updatedAt
    });
  });
  r.subtotal = subtotal;
  put_(tables.bills, r);
  tables.bills.cancelled.set(r.id, r.cancelled);
  paymentFlag_(tables.payments, r.id, r.cancelled);
}
function apply_(tables, collection, doc) {
  if (!doc.name.startsWith(ROOT + '/') || !doc.fields || !doc.fields.updatedAt ||
      !doc.fields.updatedAt.timestampValue) throw Error('Unexpected Firestore name or updatedAt type.');
  const path = doc.name.slice(ROOT.length + 1).split('/');
  const r = decode_(doc.fields);
  r.id = path[path.length - 1];
  if (collection === 'payments') {
    if (path.length !== 4 || path[0] !== 'bills' || path[2] !== 'payments') return;
    r.billId = path[1];
    // During initial pagination a payment may arrive before its bill. The bill pass fills this flag.
    r.cancelled = tables.bills.cancelled.has(r.billId) ? tables.bills.cancelled.get(r.billId) : '';
    put_(tables.payments, r);
  } else if (path.length === 2 && path[0] === collection) {
    if (collection === 'bills') bill_(tables, r);
    else { r.archived = r.archived === true; put_(tables.customers, r); }
  }
}

// Fixed target ranges make network retries idempotent. RAW prevents formulas and phone coercion.
function write_(fileId, tables) {
  const ranges = [];
  Object.keys(tables).forEach(k => {
    const t = tables[k];
    if (!t.dirty.size) return;
    const capacity = t.sheet.getMaxRows();
    if (t.next - 1 > capacity) t.sheet.insertRowsAfter(capacity, t.next - 1 - capacity);
    let previous, block;
    Array.from(t.dirty.keys()).sort((a, b) => a - b).forEach(row => {
      const change = t.dirty.get(row);
      if (!block || row !== previous + 1 || change.column !== block.column || block.values.length >= 200) {
        block = {title: t.title, row: row, column: change.column, values: []};
        ranges.push(block);
      }
      block.values.push(change.values);
      previous = row;
    });
  });
  SpreadsheetApp.flush();
  for (let start = 0; start < ranges.length; start += 100) {
    const data = ranges.slice(start, start + 100).map(b => {
      const lastCol = String.fromCharCode(b.column.charCodeAt(0) + b.values[0].length - 1);
      const lastRow = b.row + b.values.length - 1;
      const range = "'" + b.title + "'!" + b.column + b.row + ':' + lastCol + lastRow;
      return {range: range, values: b.values};
    });
    api_('Sheets', 'https://sheets.googleapis.com/v4/spreadsheets/' + fileId + '/values:batchUpdate',
      {valueInputOption: 'RAW', data: data});
  }
  Object.keys(tables).forEach(k => tables[k].dirty.clear());
}

function runExport_(reset) {
  const lock = LockService.getScriptLock();
  if (!lock.tryLock(1000)) {
    if (reset) throw Error('A sync is running. Retry initialSync when it finishes.');
    console.log('Skipped overlapping trigger.');
    return;
  }
  const started = Date.now();
  const props = PropertiesService.getScriptProperties();
  let prefix, stage = 'configuration';
  const counts = {bills: 0, payments: 0, customers: 0};
  try {
    const id = destination_();
    prefix = prefix_(id);
    stage = 'privacy';
    checkPrivate_(id);
    stage = 'sheet layout';
    const tables = tables_(SpreadsheetApp.openById(id));
    // A newly recreated tab needs its history even if other tabs already have checkpoints.
    if (reset || Object.keys(tables).some(k => tables[k].newTab)) {
      props.deleteProperty(prefix + 'cursors');
    }
    const cursors = JSON.parse(props.getProperty(prefix + 'cursors') || '{}');
    const queue = COLLECTIONS.slice();
    // Rotate collections between pages so a long invoice history does not block payments.
    while (queue.length && Date.now() - started < BUDGET_MS) {
      const name = queue.shift();
      stage = 'reading ' + name;
      const docs = page_(name, cursors[name]);
      if (!docs.length) continue;
      stage = 'mapping ' + name;
      docs.forEach(doc => apply_(tables, name, doc));
      stage = 'writing ' + name;
      write_(id, tables);
      const end = docs[docs.length - 1];
      cursors[name] = [end.fields.updatedAt, {referenceValue: end.name}];
      stage = 'checkpoint ' + name;
      props.setProperty(prefix + 'cursors', JSON.stringify(cursors));
      counts[name] += docs.length;
      if (docs.length === PAGE) queue.push(name);
    }
    const result = {
      state: queue.length ? 'catching up' : 'synced',
      at: new Date().toISOString(), counts: counts, durationMs: Date.now() - started
    };
    props.setProperty(prefix + 'status', JSON.stringify(result));
    console.log(JSON.stringify(result));
    return result;
  } catch (e) {
    // Apps Script exceptions may contain file IDs, cell data or URLs. Log only known diagnostics.
    const detail = String(e.message || '');
    const safe = /^(Drive HTTP|Firestore HTTP|Sheets HTTP|Drive network|Firestore network|Sheets network|Unexpected headers|Missing or duplicate key|Export blocked|Set SHEET_ID|Check PROJECT_ID|Unexpected Firestore|Bill is missing|Invalid bill line|Invalid cell|Integer exceeds)/.test(detail)
      ? detail : 'Check permissions, service limits and the destination layout.';
    const failure = {state: 'failed', at: new Date().toISOString(), stage, reason: safe, counts};
    console.error(JSON.stringify(failure));
    if (prefix) {
      try { props.setProperty(prefix + 'status', JSON.stringify(failure)); } catch (_) {
        console.warn('Could not save failure status.');
      }
    }
    throw Error('Export failed during ' + stage + '. ' + safe);
  } finally {
    lock.releaseLock();
  }
}
