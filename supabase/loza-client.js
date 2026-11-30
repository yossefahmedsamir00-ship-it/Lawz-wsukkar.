/* Loza & Sokkar Supabase browser client.
   Only the project anon/publishable key belongs here. Never add a service_role key.
*/
(function(){
 const CONFIG_KEY='loza_supabase_config', SESSION_KEY='loza_supabase_session';
 const DEFAULT_CONFIG={
  url:'https://kndqyctegqypvxzdydcy.supabase.co',
  key:'sb_publishable_KWoyePVPyvPY1KduLllX7w_ldHxukTV'
 };
 const config=()=>{try{const saved=JSON.parse(localStorage.getItem(CONFIG_KEY)||'{}');return {url:saved.url||DEFAULT_CONFIG.url,key:saved.key||DEFAULT_CONFIG.key}}catch{return DEFAULT_CONFIG}};
 const session=()=>{try{return JSON.parse(localStorage.getItem(SESSION_KEY)||'null')}catch{return null}};
 function save(url,key){
  url=String(url||'').trim();while(url.endsWith('/'))url=url.slice(0,-1);key=String(key||'').trim();
  let parsed;try{parsed=new URL(url)}catch{throw Error('رابط مشروع Supabase غير صحيح')}
  if(parsed.protocol!=='https:'||!parsed.hostname.endsWith('.supabase.co')||parsed.pathname!=='/')throw Error('رابط مشروع Supabase غير صحيح');
  if(!key||key.length<20)throw Error('Anon / publishable key غير صحيح');
  localStorage.setItem(CONFIG_KEY,JSON.stringify({url,key}));
 }
 function clear(){localStorage.removeItem(CONFIG_KEY);localStorage.removeItem(SESSION_KEY)}
 async function auth(path,body){
  const c=config();if(!c.url||!c.key)throw Error('احفظ رابط Supabase وAnon key أولاً');
  const res=await fetch(c.url+'/auth/v1/'+path,{method:'POST',headers:{apikey:c.key,'Content-Type':'application/json'},body:JSON.stringify(body)});
  const data=await res.json().catch(()=>({}));
  if(!res.ok)throw Error(data.msg||data.message||data.error_description||'فشل تسجيل الدخول ('+res.status+')');
  return data;
 }
 async function signIn(email,password){
  const data=await auth('token?grant_type=password',{email:String(email||'').trim(),password:String(password||'')});
  localStorage.setItem(SESSION_KEY,JSON.stringify(data));return data;
 }
 async function signOut(){
  const c=config(),s=session();if(c.url&&c.key&&s?.access_token)await fetch(c.url+'/auth/v1/logout',{method:'POST',headers:{apikey:c.key,Authorization:'Bearer '+s.access_token}});
  localStorage.removeItem(SESSION_KEY);
 }
 async function request(table,method='GET',body=null,query=''){
  const c=config();if(!c.url||!c.key)throw Error('Supabase غير متصل');
  const s=session();
  const headers={apikey:c.key,'Content-Type':'application/json'};
  if(s?.access_token)headers.Authorization='Bearer '+s.access_token;
  else if(c.key.startsWith('eyJ'))headers.Authorization='Bearer '+c.key;
  if(method==='POST')headers.Prefer='return=representation,resolution=merge-duplicates';else if(method==='PATCH')headers.Prefer='return=representation';
  const res=await fetch(c.url+'/rest/v1/'+table+(query?'?'+query:''),{method,headers,body:body===null?undefined:JSON.stringify(body)});
  const raw=await res.text();if(!res.ok)throw Error('Supabase '+res.status+': '+raw.slice(0,350));
  if(!raw)return null;try{return JSON.parse(raw)}catch{return raw}
 }
 const one=(table,row)=>request(table,'POST',row,'on_conflict=id');
 const update=(table,id,row)=>request(table,'PATCH',row,'id=eq.'+encodeURIComponent(id));
 const remove=(table,id)=>request(table,'DELETE',null,'id=eq.'+encodeURIComponent(id));
 async function uploadImage(file){
  const c=config(),s=session();if(!c.url||!c.key||!s?.access_token)throw Error('سجّلي دخول المالك لرفع الصور إلى Storage');
  const ext=(String(file.name||'image.jpg').split('.').pop()||'jpg').toLowerCase().replace(/[^a-z0-9]/g,'')||'jpg';
  const path=Date.now()+'-'+Math.random().toString(36).slice(2,9)+'.'+ext;
  const res=await fetch(c.url+'/storage/v1/object/loza-products/'+path,{method:'POST',headers:{apikey:c.key,Authorization:'Bearer '+s.access_token,'Content-Type':file.type||'image/jpeg','x-upsert':'true'},body:file});
  if(!res.ok)throw Error('فشل رفع الصورة: '+(await res.text()).slice(0,250));
  return c.url+'/storage/v1/object/public/loza-products/'+path;
 }
 window.LozaDB={
  config,session,save,clear,signIn,signOut,request,upsert:one,update,remove,uploadImage,
  products:()=>request('products','GET',null,'active=eq.true&select=*&order=created_at.desc'),
  adminProducts:()=>request('products','GET',null,'select=*&order=created_at.desc'),
  orders:()=>request('orders','GET',null,'select=*&order=created_at.desc'),
  messages:()=>request('messages','GET',null,'select=*&order=created_at.desc'),
  payments:()=>request('payment_methods','GET',null,'enabled=eq.true&select=*'),
  adminPayments:()=>request('payment_methods','GET',null,'select=*'),
  storeSettings:()=>request('store_settings','GET',null,'id=eq.true&select=id,store_name,settings&limit=1'),
  saveStoreSettings:settings=>request('store_settings','POST',{id:true,store_name:String(settings?.storeName||'Loza & Sokkar'),settings:settings||{}},'on_conflict=id'),
  submitOrder:payload=>request('orders','POST',payload),
  sendMessage:payload=>request('messages','POST',payload)
 };
})();