// Offline Apps Script harness. Run from project root.
const vm=require('node:vm'),fs=require('node:fs'),assert=require('node:assert/strict');
const sheets={},props={PROJECT_ID:'demo-angel',SHEET_ID:'mock'};
class Sheet{
 rows=[];
 getLastRow(){return this.rows.length;}
 appendRow(row){this.rows.push(row);}
 getDataRange(){return {getValues:()=>this.rows};}
 getRange(row){return {setValues:([values])=>this.rows[row-1]=values};}
}
const file={getId:()=>props.SHEET_ID,getSheetByName:k=>sheets[k],insertSheet:k=>sheets[k]=new Sheet()};
const data={bills:[{id:'1',number:'AME-1',lines:[{name:'A',qty:2,rate:250},{name:'B',qty:1,rate:100}],received:200,cancelled:false}],payments:[{id:'a',amount:200,note:'private'}],customers:[{id:'c',name:'=123'}]};
const context={
 PropertiesService:{getScriptProperties:()=>({getProperty:k=>props[k],setProperty:(k,v)=>props[k]=v})},
 SpreadsheetApp:{openById:()=>file,flush:()=>{}},
 LockService:{getScriptLock:()=>({tryLock:()=>true,releaseLock:()=>{}})}
};
vm.createContext(context);
vm.runInContext(fs.readFileSync('sheets/Code.gs','utf8'),context);
function encode(v){
 if(Array.isArray(v))return {arrayValue:{values:v.map(encode)}};
 if(typeof v==='object')return {mapValue:{fields:Object.fromEntries(Object.entries(v).map(([k,x])=>[k,encode(x)]))}};
 return {[typeof v==='string'?'stringValue':typeof v==='boolean'?'booleanValue':'integerValue']:v};
}
context.request=(path,method,q)=>path===':runQuery'?data[q.structuredQuery.from[0].collectionId].map(r=>({document:{name:'mock/'+r.id,fields:{...encode(r).mapValue.fields,updatedAt:{timestampValue:'2026-01-01T00:00:00Z'}}}})):{};
context.syncBilling();
context.syncBilling();
assert.equal(sheets.Bills.rows.length,2);
assert.equal(sheets.Payments.rows.length,2);
assert.equal(sheets['Bill Items'].rows[1][5],500);
assert.equal(sheets.Customers.rows[1][1],"'=123");
assert.ok(!JSON.stringify(sheets).includes('private'));
data.bills[0].cancelled=true;
data.bills[0].lines.pop();
context.syncBilling();
assert.equal(sheets['Bill Items'].rows[2][7],true);
assert.equal(sheets['Bill Items'].rows[1][6],true);
assert.ok(props['demo-angel:mock:bills']);
console.log('Sheets mapping, upserts, cancellation, private fields and checkpoint checks passed.');

