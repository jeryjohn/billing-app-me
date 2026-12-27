const assert=require('node:assert/strict');
const {initializeApp,deleteApp}=require('firebase/app');
const {initializeAuth,connectAuthEmulator,createUserWithEmailAndPassword,signInWithEmailAndPassword,signOut,sendPasswordResetEmail,getIdTokenResult}=require('firebase/auth');
const {initializeFirestore,connectFirestoreEmulator,doc,getDocFromServer,terminate,writeBatch,serverTimestamp}=require('firebase/firestore');
const {randomUUID}=require('node:crypto');
const projectId='demo-angel';
const email=randomUUID()+'@example.test',password=randomUUID();
const cache=new Map();
class TestStorage{
 type='LOCAL';
 async _isAvailable(){return true}
 async _get(k){return cache.get(k)??null}
 async _set(k,v){cache.set(k,structuredClone(v))}
 async _remove(k){cache.delete(k)}
 _addListener(){}
 _removeListener(){}
}
async function start(){
 const app=initializeApp({apiKey:'emulator-only',projectId});
 const auth=initializeAuth(app,{persistence:TestStorage});
 connectAuthEmulator(auth,'http://127.0.0.1:9197',{disableWarnings:true});
 const db=initializeFirestore(app,{});
 connectFirestoreEmulator(db,'127.0.0.1',8765);
 await auth.authStateReady();
 return {app,auth,db};
}
async function stop({app,db}){await terminate(db);await deleteApp(app);}
async function test(){
 let state=await start();
 const path='customers/'+randomUUID();
 const ref=doc(state.db,path);
 const denied=e=>e.code==='permission-denied';
 assert.equal(state.auth.currentUser,null);
 await assert.rejects(getDocFromServer(ref),denied);
 const {user}=await createUserWithEmailAndPassword(state.auth,email,password);
 await signOut(state.auth);
 await assert.rejects(signInWithEmailAndPassword(state.auth,email,randomUUID()));
 await signInWithEmailAndPassword(state.auth,email,password);
 assert.equal((await getIdTokenResult(state.auth.currentUser)).signInProvider,'password');
 await sendPasswordResetEmail(state.auth,email);
 const batch=writeBatch(state.db);
 batch.set(ref,{name:'Test record',id:ref.id,version:1,createdAt:serverTimestamp(),updatedAt:serverTimestamp()});
 await batch.commit();
 assert.equal((await getDocFromServer(ref)).data().name,'Test record');
 await stop(state);
 state=await start();
 assert.equal(state.auth.currentUser.uid,user.uid);
 const restored=doc(state.db,path);
 assert.equal((await getDocFromServer(restored)).data().name,'Test record');
 await signOut(state.auth);
 await assert.rejects(getDocFromServer(restored),denied);
 const bad=writeBatch(state.db);bad.set(restored,{name:'Denied'});
 await assert.rejects(bad.commit(),denied);
 await stop(state);
 console.log('PASS login, reset, session restoration, Firestore reads and writes, logout and access denial');
}
test().catch(e=>{console.error(e.message,e.stack?.split('\n')[1]);process.exit(1)});
