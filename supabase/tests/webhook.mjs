import {createHmac} from "node:crypto"
let fn,calls=0
globalThis.Deno={env:{get:k=>k==='META_PAGE_ID'?'22':'fixture'},serve:cb=>fn=cb}
await import('../functions/meta-leads/index.ts')
globalThis.fetch=async(url)=>{calls++;return Response.json(url.includes('graph.facebook')?{field_data:[{name:'full_name',values:['Demo']}]}:{})}
const body=JSON.stringify({object:'page',entry:[{id:'22',changes:[{field:'leadgen',value:{leadgen_id:'33'}}]}]})
for(const ok of [false,true]){
 const sig='sha256='+createHmac('sha256',ok?'fixture':'bad').update(body).digest('hex')
 const r=await fn(new Request('https://example.org',{method:'POST',body,headers:{'x-hub-signature-256':sig}}))
 if(r.status!==(ok?200:403)||calls!==(ok?2:0))throw Error('check failed')
}
console.log('Meta test passed')
