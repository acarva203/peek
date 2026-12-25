'use client'
import {useState,useEffect,useRef,type ReactNode} from 'react'
import {X,Maximize2,Minimize2,ArrowLeftRight,Eye,EyeOff,ZoomIn} from 'lucide-react'

import {photo} from './request'
export {request} from './request'
export function Dialog({title,close,children,wide=false,className=''}:{title:string;close:()=>void;children:ReactNode;wide?:boolean;className?:string}){
  const el=useRef<HTMLDialogElement>(null)
  useEffect(()=>{
    const node=el.current!
    const prev=document.body.style.overflow
    document.body.style.overflow='hidden'
    node.showModal()
    return()=>{node.close();document.body.style.overflow=prev}
  },[])
  return <dialog aria-label={title} ref={el} className={'dialog '+className+(wide?' wide':'')} onCancel={e=>{e.preventDefault();close()}} onClick={e=>{if(e.target===el.current)close()}}>
    <div className="dialogBody">
      <button onClick={close} aria-label="Close" title="Close" className="iconButton close"><X/></button>
      {children}
    </div>
  </dialog>
}
// Archived images require the same short-lived credential as captions.
// Hand only a revocable blob URL to the image element.
export function Photo({src,...props}:React.ImgHTMLAttributes<HTMLImageElement> & {src:string}){
  const image=useRef<HTMLImageElement>(null)
  const [blob,setBlob]=useState<{src:string,url:string}>()
  const privateImage=src.startsWith('/photo/')
  useEffect(()=>{
    const element=image.current
    if(!privateImage||!element)return
    const abort=new AbortController()
    let url:string|undefined
    const fetchImage=async()=>{
      try{
        const data=await photo(src,abort.signal)
        if(abort.signal.aborted)return
        url=URL.createObjectURL(data)
        setBlob({src,url})
      }catch{if(!abort.signal.aborted)element.dispatchEvent(new Event('error'))}
    }
    let observer:IntersectionObserver|undefined
    if(props.loading==='lazy'&&'IntersectionObserver' in window){
      observer=new IntersectionObserver(entries=>{
        if(entries.some(e=>e.isIntersecting)){observer?.disconnect();void fetchImage()}
      },{rootMargin:'320px'})
      observer.observe(element)
    }else void fetchImage()
    return ()=>{abort.abort();observer?.disconnect();if(url)URL.revokeObjectURL(url)}
  },[src,privateImage,props.loading])
  return <img {...props} ref={image} src={privateImage?(blob?.src===src?blob.url:undefined):src}/>
}
export function Picture({screen,face,large=false,open}:{screen:string;face:string;large?:boolean;open?:()=>void}){
  const [swap,setSwap]=useState(false),[solo,setSolo]=useState(false),[failed,setFailed]=useState(false)
  const largeImage=<Photo className={'mainImage '+(swap?'selfie':'')} alt={swap?'Webcam photo':'Laptop screen'} src={swap?face:screen} draggable={false} onError={()=>setFailed(true)} loading={large?'eager':'lazy'}/>
  return <div className={'picture'+(large?' big':'')+(swap?' swapped':'')}>
    {open?<button className="expandPic" aria-label="Open Peek" onClick={open}>{largeImage}<span className="expandIcon"><Maximize2 size={17}/></span></button>:largeImage}
    {!solo&&<button title="Swap screen and selfie" aria-label="Swap screen and selfie" className="inset" onClick={()=>setSwap(v=>!v)}><Photo loading={large?'eager':'lazy'} alt={swap?'Laptop screen':'Webcam photo'} src={swap?screen:face} onError={()=>setFailed(true)}/><span><ArrowLeftRight size={20}/></span></button>}
    {large&&<button className="solo" onClick={()=>setSolo(!solo)} title={solo?'Show inset':'Hide inset'} aria-label={solo?'Show inset':'Hide inset'}>{solo?<Eye/>:<EyeOff/>}</button>}
    {failed&&<span className="picError">Couldn’t load a photo. Refresh to try again.</span>}
  </div>
}
