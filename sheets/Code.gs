// Set PROJECT_ID and SHEET_ID in Apps Script project properties.
const props=PropertiesService.getScriptProperties();
function install(){
 for(const trigger of ScriptApp.getProjectTriggers()){
  if(trigger.getHandlerFunction()==='syncBilling') ScriptApp.deleteTrigger(trigger);
 }
 ScriptApp.newTrigger('syncBilling').timeBased().everyMinutes(15).create();
 syncBilling();
}
function request(path,method,body){
 const url='https://firestore.googleapis.com/v1/projects/'+encodeURIComponent(props.getProperty('PROJECT_ID'))+'/databases/(default)/documents'+path;
 for(let i=0;i<4;i++){
  const r=UrlFetchApp.fetch(url,{method,headers:{Authorization:'Bearer '+ScriptApp.getOAuthToken()},contentType:'application/json',payload:JSON.stringify(body),muteHttpExceptions:true});
  const code=r.getResponseCode();
  if(code<300)return JSON.parse(r.getContentText());
  if(code!==429&&code<500)throw Error('Firestore HTTP '+code);
  Utilities.sleep(500*2**i);
 }
 throw Error('Retry limit');
}
function unpack(v){
 if(v.arrayValue)return (v.arrayValue.values||[]).map(unpack);
 if(v.mapValue)return fields(v.mapValue.fields||{});
 if('integerValue' in v)return Number(v.integerValue);
 if('nullValue' in v)return '';
 return Object.values(v)[0];
}
function fields(f){return Object.fromEntries(Object.entries(f).map(([k,v])=>[k,unpack(v)]));}
function table(file,name,columns){
 const sh=file.getSheetByName(name)||file.insertSheet(name);
 const old=sh.getDataRange().getValues();
 if(!sh.getLastRow())sh.appendRow(columns);
 else if(columns.join('|')!==old[0].join('|'))throw Error('Unexpected columns in '+name);
 const index=new Map(old.slice(1).map((row,i)=>[String(row[0]),i+2]));
 const safe=v=>typeof v==='string'&&/^[=+@-]/.test(v)?"'"+v:v;
 return {index,put:r=>{
  const row=columns.map(k=>safe(r[k]??''));
  if(index.has(r.id))sh.getRange(index.get(r.id),1,1,row.length).setValues([row]);
  else {sh.appendRow(row);index.set(r.id,sh.getLastRow());}
 }};
}
function writeStatus(status){
 request('/settings/sheets','patch',{fields:{status:{stringValue:status},updatedAt:{timestampValue:new Date().toISOString()}}});
}
function syncBilling(){
 const lock=LockService.getScriptLock();
 if(!lock.tryLock(1000))return;
 try{
  const file=SpreadsheetApp.openById(props.getProperty('SHEET_ID'));
  const tables={
   bills:table(file,'Bills',['id','number','date','event','customerId','name','total','discount','received','due','status','cancelled','updatedAt']),
   payments:table(file,'Payments',['id','billId','date','amount','method','admin','updatedAt']),
   customers:table(file,'Customers',['id','name','phone','archived','updatedAt'])
  };
  const items=table(file,'Bill Items',['id','billId','name','qty','rate','amount','cancelled','removed']);
  let more=false;
  for(const [name,sheet] of Object.entries(tables)){
   const key=[props.getProperty('PROJECT_ID'),file.getId(),name].join(':');
   const cursor=props.getProperty(key);
   const q={from:[{collectionId:name,allDescendants:name==='payments'}],orderBy:['updatedAt','__name__'].map(fieldPath=>({field:{fieldPath},direction:'ASCENDING'})),limit:50};
   if(cursor)q.startAt={values:JSON.parse(cursor),before:false};
   const docs=request(':runQuery','post',{structuredQuery:q}).filter(r=>r.document).map(r=>r.document);
   for(const d of docs){
    const r=fields(d.fields);
    sheet.put(r);
    if(name==='bills'){
     const prefix=r.id+':';
     r.lines.forEach((l,i)=>items.put({...l,id:prefix+i,billId:r.id,amount:l.qty*l.rate,cancelled:r.cancelled,removed:false}));
     for(const id of items.index.keys()){
      if(id.startsWith(prefix)&&Number(id.slice(prefix.length))>=r.lines.length)items.put({id,billId:r.id,removed:true});
     }
    }
   }
   if(docs.length){
    SpreadsheetApp.flush();
    const last=docs[docs.length-1];
    props.setProperty(key,JSON.stringify([last.fields.updatedAt,{referenceValue:last.name}]));
    if(docs.length===50)more=true;
   }
  }
  writeStatus((more?'Catching up · ':'Synced · ')+new Date().toISOString());
 }catch(e){writeStatus('Failed · '+new Date().toISOString());throw e;}
 finally{lock.releaseLock();}
}
