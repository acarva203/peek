import {platform} from './platform'
import type {Post} from './model'
function encode(value: Blob){
  return new Promise<string>((resolve,reject)=>{
    const reader=new FileReader()
    reader.onload=()=>resolve((reader.result as string).split(',')[1])
    reader.onerror=()=>reject(new Error('Could not read one of your photos. Please try again.'))
    reader.readAsDataURL(value)
  })
}
export async function request<T=Post>(query='',data?:FormData|Record<string,unknown>){
  const secret=sessionStorage.getItem('peek.session')
  if(!secret)throw Error('Open Peek from the laptop icon in your '+platform.menu+'.')
  let body:string|undefined
  if(data instanceof FormData){
    const fields:Record<string,string>={action:'create'}
    for(const [key,value] of data.entries())fields[key]=typeof value==='string'?value:await encode(value)
    body=JSON.stringify(fields)
  }else if(data)body=JSON.stringify(data)
  let res:Response
  try{
    res=await fetch(query==='/prompt'?'/api/prompt':'/api/peeks',{cache:'no-store',method:body?'POST':'GET',headers:{'X-Peek':secret,'Content-Type':'application/json'},body})
  }catch{throw Error('Peek is offline. '+platform.offline)}
  const value=await res.json() as T & {error?:string}
  if(!res.ok)throw Error(value.error||'Couldn’t load your memories. Please try again.')
  return value
}
