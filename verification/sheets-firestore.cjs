// Local Firestore emulator only. Start a fresh emulator on loopback port 8765.
// Run from project root. No Google account, production URL or real data is used.
const fs = require('node:fs');
const vm = require('node:vm');
const assert = require('node:assert/strict');
const {execFileSync} = require('node:child_process');
const root = 'projects/demo-angel/databases/(default)/documents';
const base = 'http://127.0.0.1:8765/v1/' + root;
function post(suffix, body) {
  return JSON.parse(execFileSync('curl',['--fail-with-body','-sS','--max-time','15',
    '-H','Content-Type: application/json','-H','Authorization: Bearer owner',
    '--data-binary','@-',base+suffix],{input:JSON.stringify(body), encoding:'utf8'}));
}
const commit = writes => post(':commit',{writes});
const stamp='2026-12-27T10:30:00.123456Z';
const make = (name, fields) => ({update: {name:root+'/'+name, fields:{
  ...fields, updatedAt:{timestampValue:stamp}}}});
const writes=[];
for(let i=0;i<105;i++){
  writes.push(make('customers/c'+String(i).padStart(3,'0'), {name:{stringValue:'Customer '+i}}));
}
writes.push(make('bills/a',{lines:{arrayValue:{values:[{mapValue:{fields:{
  name:{stringValue:'കസേര'},qty:{integerValue:'3'},rate:{integerValue:'500'}}}}]}}}));
for(const id of ['a','b'])writes.push(make('bills/'+id+'/payments/p',{amount:{integerValue:'450'}}));
commit(writes);
const context={};
vm.createContext(context);
vm.runInContext(fs.readFileSync('sheets/Code.gs','utf8').replace("const PROJECT = 'mikheal-events';","const PROJECT = 'demo-angel';"),context);
context.api_=(service,url,body)=>{
  assert.equal(service,'Firestore');
  assert.equal(url,'https://firestore.googleapis.com/v1/'+root+':runQuery');
  return post(':runQuery',body);
};
function next(name,previous){
  const last=previous.at(-1);
  return context.page_(name,[last.fields.updatedAt,{referenceValue:last.name}]);
}
const first=context.page_('customers');
assert.equal(first.length,100);
const second=next('customers',first);
assert.equal(second.length,5);
assert.equal(next('customers',second).length,0);
assert.equal(new Set([...first,...second].map(d=>d.name)).size,105);
const payments=context.page_('payments');
assert.equal(payments.length,2);
assert.equal(next('payments',payments).length,0);
const bill=context.page_('bills')[0];
assert.equal(context.decode_(bill.fields).lines[0].name,'കസേര');
const edit=make('bills/a/payments/p',{amount:{integerValue:'800'}});
edit.update.fields.updatedAt.timestampValue='2026-12-27T10:30:00.123457Z';
commit([edit]);
const updates=next('payments',payments);
assert.equal(updates.length,1);
assert.equal(context.decode_(updates[0].fields).amount,800);
console.log('PASS Firestore REST runQuery, exact cursor boundaries, nested fields and cross-bill payment updates');
