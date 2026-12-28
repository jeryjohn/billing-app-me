// No network, Firebase account or Google credentials required. Run from the project root.
const fs = require('node:fs');
const vm = require('node:vm');
const assert = require('node:assert/strict');
const props = {SHEET_ID: 'private-test-sheet-id'};
const root = 'projects/mikheal-events/databases/(default)/documents/';
const tables = new Map(), logs = [], triggers = [], waits = [], requests = [];
let shared = false, owned = true, locked = false, transient = 0, failure = 0, loseResponse = false;
let failCheckpoint = false, network = false, driveId = '';
const data = {bills: [], customers: [], payments: []};
const t1 = '2026-12-27T04:00:00.123456Z', t2 = '2026-12-27T04:00:00.123457Z';
const line = {itemId: 'chair', name: 'കസേര', qty: 100, rate: 1500, unit: 'piece'};
const bill = {number: 'AME-000001', date: '2026-12-27', event: null, customerId: 'c1',
  name: '=1+1', phone: '00123', received: 100000, total: 350000, discount: 0, due: 250000,
  status: 'Partial', method: 'Cash', lastPaymentId: 'pay', cancelled: false,
  lines: [line, {name:'Sound', qty:1, rate:200000, unit:'event', itemId:null}]};
function encode(value) {
  if (value === null) return {nullValue: null};
  if (Array.isArray(value)) return {arrayValue:{values:value.map(encode)}};
  if (typeof value === 'object') return {mapValue:{fields:Object.fromEntries(
    Object.entries(value).map(([k,v])=>[k,encode(v)]))}};
  if (typeof value === 'number') return {integerValue:String(value)};
  return typeof value === 'boolean' ? {booleanValue:value} : {stringValue:value};
}
function seed(name, path, values, ts=t1) {
  const fields = encode({id:'untrusted-field',version:1,...values}).mapValue.fields;
  fields.createdAt = {timestampValue:t1};
  fields.updatedAt = {timestampValue:ts};
  data[name].push({name:root+path,fields});
}
class Sheet {
  constructor(name) { this.name=name; this.rows=[]; this.height=2; tables.set(name,this); }
  setName(name) { tables.delete(this.name); this.name=name; tables.set(name,this); }
  getName(){return this.name;}
  getLastRow(){return this.rows.length;}
  getLastColumn(){return this.rows[0]?.length||0;}
  getMaxRows(){return this.height;}
  getMaxColumns(){return 26;}
  insertRowsAfter(pos,n){assert.equal(pos,this.height);this.height+=n;}
  setFrozenRows(n){assert.equal(n,1);}
  write(row,col,values) {
    values.forEach((fields,i)=>{
      assert.ok(row+i<=this.height);
      const target=this.rows[row+i-1] ||= [];
      fields.forEach((v,j)=>{target[col+j-1]=v;});
    });
  }
  getRange(row,col,n,m) {
    const sheet=this;
    return {
      getValues(){return Array.from({length:n},(_,i)=>Array.from({length:m},(_,j)=>
        sheet.rows[row+i-1]?.[col+j-1]??''));},
      setValues(v){sheet.write(row,col,v);return this;},
      setFontWeight(){return this;},setFontColor(){return this;},setBackground(){return this;}
    };
  }
}
new Sheet('Sheet1');
const file={getSheets:()=>Array.from(tables.values()), getSheetByName:k=>tables.get(k),
  insertSheet:k=>new Sheet(k)};
function records(name) {
  const [cols,...rows]=tables.get(name).rows;
  return rows.map(row=>Object.fromEntries(cols.map((c,i)=>[c,row[i]])));
}
const response=(status,body)=>({getResponseCode:()=>status,getContentText:()=>JSON.stringify(body)});
function fetch(url,options) {
  requests.push(url);
  assert.equal(options.headers.Authorization,'Bearer unit-test');
  assert.equal(options.followRedirects,false);
  if(url.startsWith('https://www.googleapis.com/drive/v3/files/')){
    return response(200,{ownedByMe:owned,shared,driveId,mimeType:'application/vnd.google-apps.spreadsheet'});
  }
  const body=JSON.parse(options.payload);
  assert.equal(options.method,'post');
  if(url==='https://firestore.googleapis.com/v1/'+root.slice(0,-1)+':runQuery'){
    if(network){network=false;throw Error('network interruption');}
    if(transient>0){transient--;return response(429,{});}
    if(failure)return response(failure,{error:'secret response'});
    const q=body.structuredQuery;
    const name=q.from[0].collectionId;
    assert.equal(q.from[0].allDescendants,name==='payments');
    assert.deepEqual(q.orderBy.map(o=>o.field.fieldPath),['updatedAt','__name__']);
    const sortKey=d=>d.fields.updatedAt.timestampValue+'|'+d.name;
    let docs=data[name].slice().sort((a,b)=>sortKey(a)<sortKey(b)?-1:1);
    if(q.startAt){
      assert.equal(q.startAt.before,false);
      const [ts,id]=q.startAt.values;
      docs=docs.filter(d=>sortKey(d)>ts.timestampValue+'|'+id.referenceValue);
    }
    return response(200,docs.length?docs.slice(0,q.limit).map(document=>({document})):[{readTime:t1}]);
  }
  assert.equal(url,'https://sheets.googleapis.com/v4/spreadsheets/'+props.SHEET_ID+'/values:batchUpdate');
  assert.equal(body.valueInputOption,'RAW');
  for(const block of body.data){
    const [,name,col,row,endCol,endRow]=/^'(.+)'!([A-Z])(\d+):([A-Z])(\d+)$/.exec(block.range);
    assert.equal(Number(endRow)-Number(row)+1,block.values.length);
    assert.equal(endCol.charCodeAt(0)-col.charCodeAt(0)+1,block.values[0].length);
    tables.get(name).write(Number(row),col.charCodeAt(0)-64,block.values);
  }
  if(loseResponse){loseResponse=false;return response(503,{});}
  return response(200,{});
}
const script={
  SpreadsheetApp:{openById:id=>{assert.equal(id,props.SHEET_ID);return file;},flush(){}},
  PropertiesService:{getScriptProperties:()=>({
    getProperty:k=>props[k],deleteProperty:k=>delete props[k],
    setProperty:(k,v)=>{if(failCheckpoint && k.endsWith('cursors'))throw Error('quota');
      props[k]=v;}
  })},
  ScriptApp:{
    getOAuthToken:()=> 'unit-test',getProjectTriggers:()=>triggers.slice(),
    deleteTrigger:t=>triggers.splice(triggers.indexOf(t),1),
    newTrigger:name=>({timeBased(){return this;},everyMinutes(n){assert.equal(n,5);return this;},
      create(){triggers.push({getHandlerFunction:()=>name});}})
  },
  UrlFetchApp:{fetch},Utilities:{sleep:ms=>waits.push(ms)},
  LockService:{getScriptLock:()=>({tryLock:()=>!locked,waitLock(){},releaseLock(){}})},
  console:{log:x=>logs.push(x),warn:x=>logs.push(x),error:x=>logs.push(x)}
};
vm.createContext(script);
vm.runInContext(fs.readFileSync('sheets/Code.gs','utf8'),script);
seed('bills','bills/b1',bill);
seed('bills','bills/b2',{...bill,number:'AME-000002',lines:[line],total:150000,due:50000});
for(const parent of ['b1','b2'])seed('payments','bills/'+parent+'/payments/pay',
  {billId:'wrong',date:bill.date,method:'Cash',admin:'uid',note:'private reference',amount:100000});
for(let i=0;i<205;i++)seed('customers','customers/c'+i,{name:'Customer '+i,phone:'+91001'});
shared=true;
assert.throws(()=>script.initialSync(),/blocked/);
shared=false;
owned=false;
assert.throws(()=>script.initialSync(),/blocked/);
owned=true;
driveId='shared-drive';
assert.throws(()=>script.initialSync(),/blocked/);
driveId='';
assert.equal(requests.length,3);
assert.equal(tables.size,1);
locked=true;script.incrementalSync();locked=false;
assert.equal(requests.length,3);
transient=1;network=true;loseResponse=true;failCheckpoint=true;
assert.throws(()=>script.initialSync(),/checkpoint/);
assert.equal(waits.length,3);
failCheckpoint=false;
assert.equal(script.incrementalSync().state,'synced');
assert.deepEqual([...tables.keys()],['Bills','Bill Items','Payments','Customers']);
assert.equal(records('Bills').length,2);
assert.equal(records('Bill Items').length,3);
assert.equal(records('Payments').length,2);
assert.equal(records('Customers').length,205);
assert.equal(records('Customers')[0].phone,'+91001');
assert.equal(records('Bills')[0].subtotal,350000);
assert.equal(records('Bills')[0].name,'=1+1');
assert.equal(records('Bills')[0].phone,'00123');
assert.equal(records('Bills')[0].id,'b1');
assert.equal(records('Bill Items')[0].amount,150000);
assert.equal(records('Bill Items')[0].name,'കസേര');
assert.equal(records('Payments')[0].billId,'b1');
assert.ok(!JSON.stringify(records('Payments')).includes('private reference'));
assert.equal(script.incrementalSync().counts.customers,0);
data.bills.shift();
seed('bills','bills/b1',{...bill,lines:[line],total:150000,received:150000,due:0,status:'Paid',cancelled:true},t2);
const changed=script.incrementalSync();
assert.equal(changed.counts.bills,1);
assert.equal(changed.counts.payments,0);
assert.equal(records('Payments')[0].cancelled,true);
assert.equal(records('Payments')[1].cancelled,false);
assert.equal(records('Bill Items')[0].cancelled,true);
assert.equal(records('Bill Items')[1].removed,true);
assert.equal(records('Bills')[0].due,0);
data.payments.shift();
seed('payments','bills/b1/payments/pay',{amount:150000,method:'UPI',admin:'uid'},t2);
data.customers.shift();
seed('customers','customers/c0',{name:'Changed',archived:true},t2);
script.incrementalSync();
assert.equal(records('Customers')[0].archived,true);
assert.equal(records('Payments')[0].amount,150000);
assert.equal(records('Payments')[0].cancelled,true);
script.initialSync();
assert.equal(records('Payments').length,2);
assert.equal(records('Customers').length,205);
assert.equal(records('Bill Items').length,3);
tables.delete('Bill Items');
script.incrementalSync();
assert.equal(records('Bill Items').length,2);
assert.equal(records('Customers').length,205);
assert.equal(records('Payments').length,2);
const key=Object.keys(props).find(k=>k.endsWith('cursors'));
const saved=props[key];
failure=403;
assert.throws(()=>script.incrementalSync(),/403/);
assert.equal(props[key],saved);
failure=503;
assert.throws(()=>script.incrementalSync(),/5 attempt/);
assert.equal(props[key],saved);
assert.ok(!logs.join('').includes('secret response'));
failure=0;
triggers.push({getHandlerFunction:()=> 'syncBilling'},{getHandlerFunction:()=> 'other'});
script.installTrigger();script.installTrigger();
assert.deepEqual(triggers.map(t=>t.getHandlerFunction()),['other','incrementalSync']);
script.removeTrigger();
assert.equal(triggers.length,1);
tables.get('Bills').rows.push(tables.get('Bills').rows[1].slice());
assert.throws(()=>script.incrementalSync(),/duplicate key/);
console.log('PASS privacy, pagination, path IDs, amounts, updates, cancellations, retry/replay, locks and 5-minute trigger');
