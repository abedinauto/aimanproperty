/* Aiman Property cloud adapter — staging only, not loaded by index.html.
 * Requires the isolated aiman-property project and reviewed draft schema.
 * No service-role key; session lives in memory; RLS enforces authorization.
 * Public lead submission remains disabled until anti-abuse endpoint is ready.
 */
export function createPropertyCloud({projectRef,publishableKey,fetchImpl=globalThis.fetch}){
 if(!/^[a-z0-9]{20}$/.test(projectRef)||!/^sb_publishable_[A-Za-z0-9_-]+$/.test(publishableKey)) throw Error('Konfigurasi projek atau publishable key tidak sah.');
 if(['abqrgiebeoyzowvxeggj','buzpdyvvoiqgbeventwm'].includes(projectRef)) throw Error('Projek AbeDin Auto tidak dibenarkan.');
 const base='https://'+projectRef+'.supabase.co';
 let token=null,expires=0;
 function adminToken(){if(!token||Date.now()>=expires){token=null;throw Error('Sila log masuk semula.')}return token}
 async function request(path,{method='GET',body,admin=false,accessToken,headers={}}={}){
  const auth=admin?adminToken():accessToken;
  const res=await fetchImpl(base+path,{method,headers:{apikey:publishableKey,...(auth?{Authorization:'Bearer '+auth}:{}),...(body!==undefined?{'Content-Type':'application/json'}:{}),...headers},...(body!==undefined?{body:headers['Content-Type']&&headers['Content-Type']!=='application/json'?body:JSON.stringify(body)}:{})});
  if(!res.ok){if(res.status===401&&admin){token=null;expires=0}throw Error('Permintaan gagal ('+res.status+').')}
  if(res.status===204)return null;
  return await res.json();
 }
 const rest='/rest/v1/';
 const tables={properties:'ap_properties',settings:'ap_settings',content:'ap_content',leads:'ap_leads'};
 const editable={
 properties:['title','area','type','purpose','price','beds','baths','size','status','featured','description','image'],
 settings:['brand','agent','phone','headline','intro','hero','logo','registration','promo','show_promo','rate','years','deposit','show_featured','show_favorites','show_faq','show_loan','show_benefits'],
 content:['kind','title','body','position','published'],
 leads:['property_id','name','phone','kind','status','note']
 };
 function pick(kind,value){if(!editable[kind]||!value||typeof value!=='object')throw Error('Data tidak sah.');return Object.fromEntries(editable[kind].filter(k=>Object.hasOwn(value,k)).map(k=>[k,value[k]]))}
 function recordId(kind,id){if(kind==='settings'){if(id!==true)throw Error('Tetapan mesti rekod utama.');return 'true'}if(!/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(id))throw Error('ID tidak sah.');return encodeURIComponent(id)}
 function table(kind){if(!Object.hasOwn(tables,kind))throw Error('Modul tidak sah.');return tables[kind]}
 async function signIn(email,password){
  token=null;expires=0;
  const session=await request('/auth/v1/token?grant_type=password',{method:'POST',body:{email,password}});
  if(!session?.access_token||!session.user?.id)throw Error('Log masuk gagal.');
  const rows=await request(rest+'ap_admins?select=user_id&user_id=eq.'+encodeURIComponent(session.user.id),{accessToken:session.access_token});
  if(!Array.isArray(rows)||rows.length!==1||rows[0].user_id!==session.user.id){try{await request('/auth/v1/logout',{method:'POST',accessToken:session.access_token})}catch{}throw Error('Akaun ini bukan admin.')}
  token=session.access_token;expires=Date.now()+Math.max(0,Number(session.expires_in||0)-30)*1000;
  return {id:session.user.id};
 }
 async function signOut(){const old=token;token=null;expires=0;if(old)await request('/auth/v1/logout',{method:'POST',accessToken:old})}
 async function publicCatalog(){const [properties,settings,content]=await Promise.all([
  request(rest+'ap_properties?select=*&status=eq.Tersedia&order=created_at.desc'),
  request(rest+'ap_settings?select=*&id=eq.true'),
  request(rest+'ap_content?select=*&published=eq.true&order=position.asc')
 ]);return {properties,settings:settings[0]||null,content}}
 async function list(kind){return request(rest+table(kind)+'?select=*',{admin:true})}
 async function insert(kind,value){if(kind==='settings')throw Error('Gunakan edit tetapan.');return request(rest+table(kind),{admin:true,method:'POST',headers:{Prefer:'return=representation'},body:pick(kind,value)})}
 async function update(kind,id,value){const rows=await request(rest+table(kind)+'?id=eq.'+recordId(kind,id),{admin:true,method:'PATCH',headers:{Prefer:'return=representation'},body:pick(kind,value)});if(rows.length!==1)throw Error('Rekod tidak dikemas kini.');return rows[0]}
 async function remove(kind,id){if(kind==='settings')throw Error('Tetapan utama tidak boleh dipadam.');const rows=await request(rest+table(kind)+'?id=eq.'+recordId(kind,id),{admin:true,method:'DELETE',headers:{Prefer:'return=representation'}});if(rows.length!==1)throw Error('Rekod tidak dipadam.');return true}
 async function uploadImage(file){
  const ext={'image/jpeg':'jpg','image/png':'png','image/webp':'webp'}[file?.type];
  if(!ext||!file.size||file.size>2097152)throw Error('JPEG, PNG atau WebP sahaja, maksimum 2 MB.');
  const path='ap-public-images/'+globalThis.crypto.randomUUID()+'.'+ext;
  await request('/storage/v1/object/'+path,{admin:true,method:'POST',body:file,headers:{'Content-Type':file.type,'x-upsert':'false'}});
  return base+'/storage/v1/object/public/'+path;
 }
 return Object.freeze({signIn,signOut,publicCatalog,list,insert,update,remove,uploadImage});
}
