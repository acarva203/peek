import {platform} from './platform'
import type {Post} from './model'
let closed=false, active=false, leaving=false
// A reload cancels in-flight requests. An outgoing document must never
// clear the credential of the next one. Restored pages lock on pageshow.
window.addEventListener('pagehide',()=>{leaving=true})
window.addEventListener('pageshow',()=>{leaving=false})
export function lock(){
  if(closed||leaving)return
  closed=true
  try{sessionStorage.removeItem('peek.session')}catch{}
  window.dispatchEvent(new Event('peek-lock'))
}
export function lockTab(){
  const key=sessionStorage.getItem('peek.session')
  lock()
  if(key)void fetch('/api/lock',{method:'POST',headers:{'X-Peek':key},cache:'no-store',redirect:'error',keepalive:true}).catch(()=>{})
}
export async function connect(grant:string|null){
  if(grant){
    sessionStorage.removeItem('peek.session')
    const response=await fetch('/api/session',{method:'POST',headers:{'X-Peek':grant},cache:'no-store',redirect:'error',signal:AbortSignal.timeout(10000)})
    if(!response.ok)throw Error()
    const {session}=await response.json()
    if(!session||closed)throw Error()
    sessionStorage.setItem('peek.session',session)
  }
  if(!sessionStorage.getItem('peek.session'))throw Error()
  const touch=()=>{if(!document.hidden)active=true}
  for(const event of ['pointerdown','keydown','wheel','touchstart'])window.addEventListener(event,touch,{passive:true})
}
async function local(path:string,body?:string,signal?:AbortSignal){
  const secret=sessionStorage.getItem('peek.session')
  if(!secret||closed){lock();throw Error('Peek is locked.')}
  const headers:Record<string,string>={'X-Peek':secret}
  if(body)headers['Content-Type']='application/json'
  if(active&&path==='/api/prompt'){headers['X-Peek-Active']='1';active=false}
  try{
    const res=await fetch(path,{method:body?'POST':'GET',headers,body,cache:'no-store',redirect:'error',
      signal:signal??AbortSignal.timeout(path==='/api/prompt'?8000:60000)})
    if(res.status===401||res.status===403||closed){lock();throw Error('Peek is locked.')}
    return res
  }catch(error){
    // An image request can be cancelled independently during a render or
    // navigation. Only a rejected credential or the heartbeat locks the tab.
    if(signal||leaving)throw error
    lock()
    throw Error('Peek is offline. '+platform.offline)
  }
}

export async function photo(path:string,signal?:AbortSignal){
  if(!/^\/photo\/[a-zA-Z0-9-]+$/.test(path))throw Error('Invalid photo.')
  const response=await local(path,undefined,signal)
  if(!response.ok||response.headers.get('content-type')!=='image/jpeg')throw Error('Couldn’t open this photo.')
  const blob=await response.blob()
  if(closed||signal?.aborted)throw Error('Peek is locked.')
  return blob
}
function encode(value: Blob){
  return new Promise<string>((resolve,reject)=>{
    const reader=new FileReader()
    reader.onload=()=>resolve((reader.result as string).split(',')[1])
    reader.onerror=()=>reject(new Error('Could not read one of your photos. Please try again.'))
    reader.readAsDataURL(value)
  })
}
export async function request<T=Post>(query='',data?:FormData|Record<string,unknown>){
  let body:string|undefined
  if(data instanceof FormData){
    const fields:Record<string,string>={action:'create'}
    for(const [key,value] of data.entries())fields[key]=typeof value==='string'?value:await encode(value)
    body=JSON.stringify(fields)
  }else if(data)body=JSON.stringify(data)
  const res=await local(query==='/prompt'?'/api/prompt':'/api/peeks',body)
  const value=await res.json() as T & {error?:string}
  if(!res.ok)throw Error(value.error||'Couldn’t load your memories. Please try again.')
  return value
}
