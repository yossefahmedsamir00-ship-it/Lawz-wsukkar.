/* Loza & Sokkar Supabase browser client.
   Only a publishable key or legacy anon key belongs here. Never add a secret/service_role key.
*/
(function(){
 const CONFIG_KEY='loza_supabase_config', SESSION_KEY='loza_supabase_session';
 const DEFAULT_CONFIG={url:'https://kndqyctegqypvxzdydcy.supabase.co',key:'sb_publishable_KWoyePVPyvPY1KduLllX7w_ldHxukTV'};
 let refreshPromise=null;
 const config=()=>{try{const saved=JSON.parse(localStorage.getItem(CONFIG_KEY)||'{}');return {url:saved.url||DEFAULT_CONFIG.url,key:saved.key||DEFAULT_CONFIG.key}}catch{return DEFAULT_CONFIG}};
 const session=()=>{try{return JSON.parse(localStorage.getItem(SESSION_KEY)||'null')}catch{return null}};
 function decodeJWT(token){try{const part=String(token||'').split('.')[1];if(!part)return {};const raw=atob(part.replace(/-/g,'+').replace(/_/g,'/'));return JSON.parse(decodeURIComponent(Array.from(raw).map(c=>'%'+c.charCodeAt(0).toString(16).padStart(2,'0')).join('')))}catch{return {}}}
 function expiresAt(s){return Number(s?.expires_at)||Number(decodeJWT(s?.access_token).exp)||0}
 function save(url,key){
  url=String(url||'').trim();while(url.endsWith('/'))url=url.slice(0,-1);key=String(key||'').trim();
  let parsed;try{parsed=new URL(url)}catch{throw Error('رابط مشروع Supabase غير صحيح')}
  if(parsed.protocol!=='https:'||!parsed.hostname.endsWith('.supabase.co')||parsed.pathname!=='/')throw Error('رابط مشروع Supabase غير صحيح');
  const publishable=key.startsWith('sb_publishable_');
  const legacyAnon=key.startsWith('eyJ')&&key.split('.').length===3&&decodeJWT(key).role==='anon';
  if(!publishable&&!legacyAnon)throw Error('استخدم Publishable Key أو anon key فقط. لا تضع Secret أو Service Role Key في المتصفح.');
  localStorage.setItem(CONFIG_KEY,JSON.stringify({url,key}));
 }
 function clear(){localStorage.removeItem(CONFIG_KEY);localStorage.removeItem(SESSION_KEY)}
 async function auth(path,body){
  const c=config();if(!c.url||!c.key)throw Error('احفظ رابط Supabase وPublishable Key أولاً');
  const res=await fetch(c.url+'/auth/v1/'+path,{method:'POST',headers:{apikey:c.key,'Content-Type':'application/json'},body:JSON.stringify(body)});
  const data=await res.json().catch(()=>({}));
  if(!res.ok)throw Error(data.msg||data.message||data.error_description||data.error||'فشل اتصال Auth ('+res.status+')');
  return data;
 }
 function persistSession(data){
  const expiresIn=Number(data.expires_in)||3600;
  const normalized={...data,expires_at:Number(data.expires_at)||Math.floor(Date.now()/1000)+expiresIn};
  localStorage.setItem(SESSION_KEY,JSON.stringify(normalized));return normalized;
 }
 async function signIn(email,password){
  const data=await auth('token?grant_type=password',{email:String(email||'').trim(),password:String(password||'')});
  return persistSession(data);
 }
 async function validSession(forceRefresh=false){
  const current=session();if(!current?.access_token)return null;
  const expiry=expiresAt(current),now=Math.floor(Date.now()/1000);
  if(!forceRefresh&&(!expiry||expiry-now>90))return current;
  if(!current.refresh_token){if(expiry&&expiry<=now){localStorage.removeItem(SESSION_KEY);return null}return current}
  if(refreshPromise)return refreshPromise;
  refreshPromise=(async()=>{
   try{const next=await auth('token?grant_type=refresh_token',{refresh_token:current.refresh_token});return persistSession(next)}
   catch(err){if(expiry>Math.floor(Date.now()/1000)+5)return current;localStorage.removeItem(SESSION_KEY);throw err}
   finally{refreshPromise=null}
  })();
  return refreshPromise;
 }
 async function updatePassword(password){
  const c=config(),current=await validSession(true);
  if(!c.url||!c.key||!current?.access_token)throw Error('سجّل دخول المالك أولاً');
  const res=await fetch(c.url+'/auth/v1/user',{method:'PUT',headers:{apikey:c.key,Authorization:'Bearer '+current.access_token,'Content-Type':'application/json'},body:JSON.stringify({password:String(password||'')})});
  const data=await res.json().catch(()=>({}));
  if(!res.ok)throw Error(data.msg||data.message||data.error_description||data.error||'تعذر تحديث كلمة المرور ('+res.status+')');
  return data;
 }
 async function uploadReceipt(file){
  const c=config(); if(!c.url||!c.key) throw Error('خدمة الدفع غير متاحة');
  const allowed=['image/jpeg','image/png','image/webp','application/pdf'];
  if(!file||!allowed.includes(file.type)) throw Error('صيغة الإيصال لازم تكون JPG أو PNG أو WEBP أو PDF');
  if(file.size<=0||file.size>5*1024*1024) throw Error('حجم الإيصال لازم يكون أكبر من صفر وبحد أقصى 5 ميجابايت');
  const res=await fetch(c.url+'/functions/v1/loza-upload-receipt',{
   method:'POST',
   headers:{apikey:c.key,'Content-Type':file.type},
   body:file
  });
  const data=await res.json().catch(()=>({}));
  if(!res.ok||data?.ok!==true||typeof data.path!=='string') throw Error(data?.error||'تعذر رفع إيصال الدفع. حاولي مرة تانية.');
  return data.path;
 }
 async function receiptSignedUrl(path){
  const c=config(),s=await validSession(); if(!s?.access_token) throw Error('سجّلي دخول المالك أولاً');
  const safePath=String(path).split('/').map(encodeURIComponent).join('/');
  const res=await fetch(c.url+'/storage/v1/object/sign/loza-payment-receipts/'+safePath,{method:'POST',headers:{apikey:c.key,Authorization:'Bearer '+s.access_token,'Content-Type':'application/json'},body:JSON.stringify({expiresIn:300})});
  const data=await res.json().catch(()=>({})); if(!res.ok) throw Error(data.message||'تعذر فتح إيصال الدفع');
  return data.signedURL?.startsWith('http')?data.signedURL:c.url+'/storage/v1'+data.signedURL;
 }
 async function signOut(){
  const c=config(),s=session();
  try{if(c.url&&c.key&&s?.access_token)await fetch(c.url+'/auth/v1/logout',{method:'POST',headers:{apikey:c.key,Authorization:'Bearer '+s.access_token}})}
  finally{localStorage.removeItem(SESSION_KEY)}
 }
 async function request(table,method='GET',body=null,query='',prefer=null){
  const c=config();if(!c.url||!c.key)throw Error('Supabase غير متصل');
  const s=await validSession();
  const headers={apikey:c.key,'Content-Type':'application/json'};
  if(s?.access_token)headers.Authorization='Bearer '+s.access_token;
  else if(c.key.startsWith('eyJ'))headers.Authorization='Bearer '+c.key;
  if(method==='POST')headers.Prefer=prefer||'return=representation';
  else if(method==='PATCH')headers.Prefer='return=representation';
  const res=await fetch(c.url+'/rest/v1/'+table+(query?'?'+query:''),{method,headers,body:body===null?undefined:JSON.stringify(body)});
  const raw=await res.text();if(!res.ok)throw Error('Supabase '+res.status+': '+raw.slice(0,350));
  if(!raw)return null;try{return JSON.parse(raw)}catch{return raw}
 }
 const one=(table,row)=>request(table,'POST',row,'on_conflict=id','return=representation,resolution=merge-duplicates');
 const update=(table,id,row)=>request(table,'PATCH',row,'id=eq.'+encodeURIComponent(id));
 const remove=(table,id)=>request(table,'DELETE',null,'id=eq.'+encodeURIComponent(id));
 async function uploadImage(file){
  const c=config(),s=await validSession();if(!c.url||!c.key||!s?.access_token)throw Error('سجّل دخول حساب المالك لرفع الصور');
  const ext=(String(file.name||'image.jpg').split('.').pop()||'jpg').toLowerCase().replace(/[^a-z0-9]/g,'')||'jpg';
  const path=Date.now()+'-'+Math.random().toString(36).slice(2,9)+'.'+ext;
  const res=await fetch(c.url+'/storage/v1/object/loza-products/'+path,{method:'POST',headers:{apikey:c.key,Authorization:'Bearer '+s.access_token,'Content-Type':file.type||'image/jpeg','x-upsert':'true'},body:file});
  if(!res.ok)throw Error('فشل رفع الصورة: '+(await res.text()).slice(0,250));
  return c.url+'/storage/v1/object/public/loza-products/'+path;
 }
 const saveStoreSettings=settings=>request('store_settings','POST',{id:true,store_name:String(settings?.storeName||'Loza & Sokkar'),settings:settings||{}},'on_conflict=id','return=representation,resolution=merge-duplicates');
 window.LozaDB={
  config,session,validSession,save,clear,signIn,signOut,updatePassword,request,upsert:one,update,remove,uploadImage,uploadReceipt,receiptSignedUrl,
  products:()=>request('products','GET',null,'active=eq.true&select=*&order=created_at.desc'),
  adminProducts:()=>request('products','GET',null,'select=*&order=created_at.desc'),
  orders:()=>request('orders','GET',null,'select=*&order=created_at.desc'),
  messages:()=>request('messages','GET',null,'select=*&order=created_at.desc'),
  payments:()=>request('payment_methods','GET',null,'enabled=eq.true&select=*'),
  adminPayments:()=>request('payment_methods','GET',null,'select=*'),
  expenses:()=>request('expenses','GET',null,'select=*&order=expense_date.desc,created_at.desc'),
  storeSettings:()=>request('store_settings','GET',null,'id=eq.true&select=id,store_name,settings&limit=1'),
  storefrontSettings:()=>request('storefront_settings','GET',null,'id=eq.true&select=id,store_name,whatsapp,instagram,facebook,tiktok&limit=1'),
  saveStoreSettings,
  saveStorefrontSettings:settings=>request('storefront_settings','POST',{id:true,store_name:String(settings?.storeName||'Loza & Sokkar'),whatsapp:String(settings?.whatsapp||'')||null,instagram:String(settings?.instagram||'')||null,facebook:String(settings?.facebook||'')||null,tiktok:String(settings?.tiktok||'')||null,updated_at:new Date().toISOString()},'on_conflict=id','return=representation,resolution=merge-duplicates'),
  submitOrder:payload=>request('orders','POST',payload,'','return=minimal'),
  sendMessage:payload=>request('messages','POST',payload,'','return=minimal'),
  customerChat:async(action,payload)=>{const c=config();if(!c.url||!c.key)throw Error('Supabase غير متصل');const res=await fetch(c.url+'/functions/v1/loza-customer-chat',{method:'POST',headers:{apikey:c.key,'Content-Type':'application/json'},body:JSON.stringify({action,...payload})});const data=await res.json().catch(()=>({}));if(!res.ok||data?.ok===false)throw Error(data?.error||'تعذر الاتصال بالمحادثة ('+res.status+')');return data},
  sendCustomerMessage:payload=>window.LozaDB.customerChat('send',payload),
  customerMessages:accessCode=>window.LozaDB.customerChat('history',{access_code:accessCode})
 };
})();