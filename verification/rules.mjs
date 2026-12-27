import {createRequire} from 'node:module';
import {readFileSync} from 'node:fs';
import assert from 'node:assert/strict';
const require=createRequire(import.meta.url);
const {initializeTestEnvironment,assertFails,assertSucceeds}=require('@firebase/rules-unit-testing');
const {doc,getDoc,setDoc,deleteDoc,collectionGroup,getDocs}=require('firebase/firestore');
const env=await initializeTestEnvironment({projectId:'demo-angel',firestore:{rules:readFileSync('firestore.rules','utf8')}});
const signedIn=(uid,provider)=>env.authenticatedContext(uid,{firebase:{sign_in_provider:provider,identities:{}}}).firestore();
try {
  await env.clearFirestore();
  for(const db of [env.unauthenticatedContext().firestore(),signedIn('anon','anonymous'),signedIn('other','google.com'),signedIn('phone','phone'),signedIn('custom','custom')]){
    await assertFails(getDoc(doc(db,'bills/1')));
    await assertFails(setDoc(doc(db,'customers/1'),{name:'Denied'}));
  }
  const first=signedIn('first','password'),second=signedIn('second','password');
  for(const path of ['items/1','bills/1','bills/1/payments/1','customers/1','settings/business','notes/1','operations/1']){
    await assertSucceeds(setDoc(doc(first,path),{name:'Saved'}));
    assert.equal((await getDoc(doc(second,path))).data().name,'Saved');
    await assertSucceeds(setDoc(doc(second,path),{name:'Updated'}));
    await assertSucceeds(deleteDoc(doc(first,path)));
  }
  await assertSucceeds(getDocs(collectionGroup(first,'payments')));
  console.log('PASS password accounts have full access. Other providers and signed-out requests were denied.');
} finally {await env.cleanup();}
