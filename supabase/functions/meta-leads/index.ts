// Deploy only after setting META_* in Supabase Edge Function secrets.
const env = (name: string) => {
  const value = Deno.env.get(name)
  if (!value) throw new Error('Missing configuration')
  return value
}
const text = new TextEncoder()
export async function verify(body: ArrayBuffer, sig:string, secret:string) {
  if (!/^sha256=[0-9a-f]{64}$/.test(sig)) return false
  const bytes = Uint8Array.from(sig.slice(7).match(/../g)!, v => parseInt(v,16))
  const key = await crypto.subtle.importKey('raw',text.encode(secret),{name:'HMAC',hash:'SHA-256'},false,['verify'])
  return crypto.subtle.verify('HMAC',key,bytes,body)
}
export async function handler(req: Request):Promise<Response> {
 try {
  const q=new URL(req.url).searchParams
  if (req.method==='GET') {
    if (q.get('hub.mode')==='subscribe' && q.get('hub.verify_token')===env('META_VERIFY_TOKEN'))
      return new Response(q.get('hub.challenge'))
    return new Response(null,{status:403})
  }
  if (req.method!=='POST') return new Response(null,{status:405})
  const body=await req.arrayBuffer()
  if(!await verify(body,req.headers.get('x-hub-signature-256')??'',env('META_APP_SECRET')))return new Response(null,{status:403})
  const payload=JSON.parse(new TextDecoder().decode(body))
  if(payload.object!=='page')return new Response(null,{status:400})
  for(const entry of payload.entry){
    if(String(entry.id)!==env('META_PAGE_ID'))continue
    for(const change of entry.changes){
      if(change.field!=='leadgen')continue
      const id=String(change.value.leadgen_id)
      if(!/^[0-9]+$/.test(id))return new Response(null,{status:400})
      const lead=await fetch('https://graph.facebook.com/'+env('META_GRAPH_VERSION')+'/'+id+'?fields=field_data',
       {headers:{authorization:'Bearer '+env('META_PAGE_TOKEN')}})
      if(!lead.ok)throw new Error('Lead lookup failed')
      const data=Object.fromEntries((await lead.json()).field_data.map((f:{name:string,values:string[]})=>[f.name,f.values[0]]))
      const key=env('SUPABASE_SERVICE_ROLE_KEY')
      const result=await fetch(env('SUPABASE_URL')+'/rest/v1/rpc/ridge_meta',{
       method:'POST',headers:{apikey:key,authorization:'Bearer '+key,'content-type':'application/json'},
       body:JSON.stringify({cid:env('META_COMPANY_ID'),external_id:id,customer:data.full_name||data.first_name||'Meta enquiry',mobile:data.phone_number||'',site:data.city||''})})
      if(!result.ok)throw new Error('Save failed')
    }
  }
  return new Response('ok')
 } catch {return new Response('Check configuration or retry',{status:503})}
}
Deno.serve(handler)
