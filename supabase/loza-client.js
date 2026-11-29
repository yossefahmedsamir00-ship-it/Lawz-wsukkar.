/* Loza & Sokkar optional Supabase REST adapter.
 * Configure with project URL and anon/public key only. Never use service-role keys here.
 * Static GitHub Pages apps require RLS policies for every exposed table.
 */
(function(){
 const KEY='loza_supabase_config';
 function config(){try{return JSON.parse(localStorage.getItem(KEY)||'{}')}catch{return {}}}
 function save(url,key){url=String(url||'').trim().replace(/\\/$/,'');key=String(key||'').trim();
  if(!/^https:\\/\\/[a-z0-9-]+\\.supabase\\.co$/i.test(url))throw Error('Supabase URL غير صحيح');
  if(!key||key.length<20)throw Error('Anon key غير صحيح');
  localStorage.setItem(KEY,JSON.stringify({url,key}));}
 function clear(){localStorage.removeItem(KEY)}
 async function request(table,method='GET',body=null,query=''){
  const c=config();if(!c.url||!c.key)throw Error('Supabase غير متصل');
  const res=await fetch(c.url+'/rest/v1/'+table+(query?'?'+query:''),{method,headers:{apikey:c.key,Authorization:'Bearer '+c.key,'Content-Type':'application/json',Prefer:method==='POST'?'return=representation':''},body:body?JSON.stringify(body):undefined});
  if(!res.ok)throw Error('Supabase error '+res.status+': '+(await res.text()).slice(0,300));
  return res.status===204?null:res.json();
 }
 window.LozaDB={config,save,clear,request,
  products:()=>request('products','GET',null,'active=eq.true&select=*&order=created_at.desc'),
  sendMessage:payload=>request('messages','POST',payload),
  submitOrder:payload=>request('orders','POST',payload),
  payments:()=>request('payment_methods','GET',null,'enabled=eq.true&select=*')
 };
})();