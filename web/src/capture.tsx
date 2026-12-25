'use client'
import {platform} from './platform'
import {useState,useRef,useCallback,useEffect} from 'react'
import {Camera,Monitor,RefreshCcw,RotateCcw,LockKeyhole,X,Check,AlertCircle,SwitchCamera,Timer,LoaderCircle,ImageUp,EyeOff,Scan} from 'lucide-react'
import {localDay, lateBy, timeText, windowEnd,lateness,type Post,type Draft} from './model'
import {Dialog,Picture,request} from './ui'

function stop(stream?:MediaStream|null){stream?.getTracks().forEach(t=>{t.onended=null;t.stop()})}
async function frame(source:HTMLVideoElement|ImageBitmap, face:boolean,mirror=false) {
  const w=source instanceof HTMLVideoElement?source.videoWidth:source.width
  const h=source instanceof HTMLVideoElement?source.videoHeight:source.height
  if(!w||!h)throw Error('Wait for both previews to appear, then try again.')
  const canvas=document.createElement('canvas')
  const scale=Math.min(1,(face?1000:2400)/Math.max(w,h))
  canvas.width=Math.round(w*scale)
  canvas.height=Math.round(h*scale)
  const ctx=canvas.getContext('2d')!
  if(mirror){ctx.translate(canvas.width,0);ctx.scale(-1,1)}
  ctx.drawImage(source,0,0,canvas.width,canvas.height)
  const jpg=(q:number)=>new Promise<Blob>((resolve,reject)=>canvas.toBlob(b=>b?resolve(b):reject(Error('Couldn’t read the photo. Try again.')),'image/jpeg',q))
  const blob=await jpg(.91)
  return blob.size>3900000 ? jpg(.74) : blob
}
const errText=(e:unknown,cam=false)=>{
  const err=e as Error
  switch(err?.name){
    case 'NotAllowedError':case 'AbortError': return cam?'Camera access is off. Allow Peek to use your camera in this browser, then try again.':'No screen was selected. Choose a window or tab, or load a screenshot below.'
    case 'NotReadableError':return cam?'Your camera may be in use. Close other video apps and try again.':'Allow screen recording for your browser in System Settings, then reopen it and try again.'
    case 'NotFoundError':return cam?'No camera was found. Connect a webcam and try again.':'No display was found. Try loading a screenshot.'
    case 'InvalidStateError':return 'Come back to the Peek tab, then choose a screen.'
    default:return err?.message||'Something went wrong. Please try again.'
  }
}
export function Capture({now,ring,onClose,onSave}:{now:number;ring:number;onClose:()=>void;onSave:(p:Post)=>void}){
  const [stage,setStage]=useState<'setup'|'live'|'review'>('setup')
  const [busy,setBusy]=useState(''),[error,setError]=useState(''),[cameraReady,setCameraReady]=useState(false),[screenReady,setScreenReady]=useState(false)
  const [images,setImages]=useState<{screen:string;face:string}|null>(null)
  const [chosen,setChosen]=useState(''),[draft,setDraft]=useState<Draft|null>(null)
  const [count,setCount]=useState(0),[delay,setDelay]=useState(false),[confirm,setConfirm]=useState(false)
  const [allowed,setAllowed]=useState({cam:true,screen:true})
  const screen=useRef<HTMLVideoElement>(null),cam=useRef<HTMLVideoElement>(null)
  const display=useRef<MediaStream|null>(null),camera=useRef<MediaStream|null>(null),uploaded=useRef<Blob|null>(null)
  const session=useRef(0),timeout=useRef<number|undefined>(undefined),file=useRef<HTMLInputElement>(null)
  const deadline=useRef(0),expiry=useRef<number|undefined>(undefined)
  const reset=useCallback(()=>{
    deadline.current=0
    clearTimeout(expiry.current)
    session.current++
    clearTimeout(timeout.current)
    stop(display.current);stop(camera.current)
    display.current=camera.current=null
    uploaded.current=null
    if(screen.current)screen.current.srcObject=null
    if(cam.current)cam.current.srcObject=null
  },[])
  function again(){
    reset();setBusy('');setError('');setStage('setup');setCameraReady(false);setScreenReady(false);setChosen('');setImages(null);setCount(0);setDraft(null);setConfirm(false)
  }
  function lost(cam:boolean){
    again();setError(cam?'Your camera disconnected. Connect it and try again.':'Screen sharing stopped. Choose your window again to take a Peek.')
  }
  useEffect(()=>{
    setAllowed({screen:!!navigator.mediaDevices?.getDisplayMedia,cam:!!navigator.mediaDevices?.getUserMedia})
    const leave=()=>{reset()}
    window.addEventListener('pagehide',leave)
    window.addEventListener('peek-lock',leave)
    return()=>{window.removeEventListener('pagehide',leave);window.removeEventListener('peek-lock',leave);reset()}
  },[reset])
  useEffect(()=>()=>{if(chosen)URL.revokeObjectURL(chosen)},[chosen])
  useEffect(()=>()=>{if(images){URL.revokeObjectURL(images.face);URL.revokeObjectURL(images.screen)}},[images])
  function expired(){
    if(!deadline.current||Date.now()<deadline.current)return false
    again();setError('The preview timed out. Start again when you’re ready.')
    return true
  }
  useEffect(()=>{
    const resume=()=>{
      if(document.hidden&&count){again();return}
      expired()
    }
    document.addEventListener('visibilitychange',resume)
    return ()=>document.removeEventListener('visibilitychange',resume)
  },[count])
  async function begin(screenshot?:File){
    reset()
    const id=session.current
    // The camera permission prompt may never settle. Start the deadline
    // before opening either device and reject grants arriving after it.
    deadline.current=Date.now()+180000
    expiry.current=window.setTimeout(()=>{
      if(id===session.current){again();setError('The preview timed out. Start again when you’re ready.')}
    },180000)
    setError('');setBusy(screenshot?'Opening image…':'Choose a window…')
    setCameraReady(false);setScreenReady(false)
    let cameraStep=false
    try{
      if (screenshot){
        if(!['image/png','image/webp','image/jpeg'].includes(screenshot.type)||screenshot.size>25e6)throw Error('Choose a PNG, JPG or WebP screenshot under 25 MB.')
        const picture=await createImageBitmap(screenshot)
        const blob=await frame(picture,false)
        picture.close()
        if(id!==session.current||expired())return
        uploaded.current=blob;setChosen(URL.createObjectURL(blob));setScreenReady(true)
      } else {
        const stream=await navigator.mediaDevices.getDisplayMedia({video:{frameRate:{ideal:10,max:15}},audio:false,selfBrowserSurface:'exclude',surfaceSwitching:'include'} as DisplayMediaStreamOptions)
        if(id!==session.current||expired()){stop(stream);return}
        display.current=stream
        stream.getVideoTracks()[0].onended=()=>lost(false)
        screen.current!.srcObject=stream
        await screen.current!.play()
        if(id!==session.current||expired())return
        setScreenReady(true)
      }
      cameraStep=true
      setBusy('Starting camera…')
      const device=await navigator.mediaDevices.getUserMedia({video:{facingMode:'user',width:{ideal:1280},height:{ideal:960},aspectRatio:{ideal:4/3}},audio:false})
      if(id!==session.current||expired()){stop(device);return}
      camera.current=device
      device.getVideoTracks()[0].onended=()=>lost(true)
      cam.current!.srcObject=device
      await cam.current!.play()
      if(id!==session.current||expired())return
      setCameraReady(true);setStage('live');setBusy('')
    }catch(e){
      if(id!==session.current)return
      again();setError(errText(e,cameraStep))
    }
  }
  async function take(){
    if(!deadline.current||expired())return
    if(document.hidden||document.documentElement.classList.contains('covered')){again();return}
    const id=session.current
    try{
      setBusy('Taking Peek…')
      // Revalidate after a delayed shutter before reading either video frame.
      await request('/prompt')
      if(id!==session.current||expired())return
      if(document.hidden||document.documentElement.classList.contains('covered')){again();return}
      if(camera.current?.getVideoTracks()[0]?.readyState!=='live'||(!uploaded.current&&display.current?.getVideoTracks()[0]?.readyState!=='live'))throw Error('One of the previews stopped. Please reconnect both devices.')
      const taken=Date.now()
      // Both draws happen in the same event turn, before either JPEG finishes encoding.
      const captures=Promise.all([uploaded.current||frame(screen.current!,false),frame(cam.current!,true,true)])
      stop(display.current);stop(camera.current)
      const [desktop,face]=await captures
      if(id!==session.current)return
      reset()
      setDraft({screen:desktop,face,caption:'',day:localDay(taken),late:lateBy(taken,ring),taken})
      setImages({face:URL.createObjectURL(face),screen:URL.createObjectURL(desktop)})
      setStage('review');setCount(0);setBusy('')
    }catch(e){if(id===session.current){again();setError(errText(e))}}
  }
  function shutter(){
    if(!delay){void take();return}
    function tick(i:number){setCount(i); if(i<=0)void take();else timeout.current=window.setTimeout(()=>tick(i-1),1000)}
    tick(3)
  }
  async function save(){
    if(!draft||busy)return
    setBusy('Saving…');setError('')
    const data=new FormData()
    data.set('face',draft.face,'face.jpg');data.set('screen',draft.screen,'screen.jpg')
    data.set('day',draft.day);data.set('caption',draft.caption);data.set('late',String(draft.late));data.set('taken',String(draft.taken))
    try{onSave(await request('',data))}catch(e){setBusy('');setError(errText(e))}
  }
  const title=stage==='setup'?'Take a Peek':stage==='live'?'Ready when you are':'Review your Peek'
  const left=windowEnd(ring)-now
  const close=()=>{if(busy==='Saving…')return;if(stage==='review'&&!confirm)setConfirm(true);else{reset();onClose()}}
  return <Dialog title={title} close={close} wide={stage!=='setup'} className="capture">
    <div className="captureHead"><h2>{title}</h2><span className="stamp"><Timer size={16}/>{draft?lateness(draft.late):left>0?timeText(left):'Late'}</span></div>
    {stage==='setup'&&<>
      <p>Choose a tab, window or screen, then allow your webcam. You’ll see both previews before taking the photo.</p>
      <div className="setupPreview" aria-hidden="true"><img src="/meadow.svg" alt=""/><div><Camera size={30}/></div><Monitor size={30}/></div>
      <p className="hint"><EyeOff size={18}/>Close sensitive tabs and hide notifications. A single window keeps the rest of your screen private.</p>
      {!allowed.cam&&<div className="notice"><AlertCircle/>Open Peek in a desktop browser with camera access, such as {platform.browsers}.</div>}
      {!allowed.screen&&allowed.cam&&<div className="notice"><AlertCircle/>This browser can’t capture a screen here. Open Peek in desktop Chrome, or choose a screenshot and take a live webcam photo.</div>}
      <div className="setupActions">
      {allowed.screen&&<button className="primary" disabled={!!busy||!allowed.cam} onClick={()=>begin()}>{busy?<LoaderCircle className="spin"/>:<Monitor/>}{busy||'Choose screen & start camera'}</button>}
      <input hidden ref={file} type="file" accept="image/png,image/jpeg,image/webp" onChange={e=>{const f=e.target.files?.[0];if(f)void begin(f);e.target.value=''}}/>
      <button className={allowed.screen?'textButton':'primary'} disabled={!!busy||!allowed.cam} onClick={()=>file.current?.click()}><ImageUp/>{!allowed.screen&&busy?busy:'Use a screenshot with my camera'}</button>
      </div>
    </>}
    <div className={'liveBox '+(stage!=='live'?'offstage':'')}>
      <video aria-label="Live screen preview" ref={screen} muted autoPlay playsInline hidden={!!chosen}/>
      {chosen&&<img src={chosen} alt="Selected screenshot"/>}
      <video aria-label="Live webcam preview" className="liveCam" ref={cam} muted autoPlay playsInline/>
      {!!count&&<div className="count">{count}</div>}
    </div>
    {stage==='live'&&<>
      <div className="liveStatus"><span className="liveDot"/> {chosen?'Screenshot selected · Camera on':'Screen and camera on'} <span>No audio</span></div>
      <div className="actionRow">
        <button className="secondary" onClick={again} disabled={!!busy||!!count}><RotateCcw/>Start over</button>
        <span className="push"/>
        <button title="3-second timer" aria-label="3-second timer" aria-pressed={delay} disabled={!!busy||!!count} className="secondary" onClick={()=>setDelay(!delay)}><Timer/>3s</button>
        <button className="primary" disabled={!!count||!!busy||!screenReady||!cameraReady} onClick={shutter}><Camera/>{busy||'Capture both'}</button>
      </div>
    </>}
    {stage==='review'&&draft&&images&&<>
      <Picture face={images.face} screen={images.screen} large/>
      <div className="reviewHint"><Check/> Camera and screen are off. Click the inset to swap views.</div>
      <input className="captionInput" aria-label="Caption" placeholder="What were you up to?" value={draft.caption} maxLength={180} onChange={e=>setDraft({...draft,caption:e.target.value})}/>
      {confirm?<div className="actionRow wrap"><strong>Discard this Peek?</strong><span className="push"/><button className="secondary" onClick={()=>setConfirm(false)}>Keep editing</button><button className="danger" onClick={close}>Discard</button></div>:
      <div className="actionRow"><button className="secondary" onClick={again} disabled={!!busy}><RefreshCcw/>Retake</button><span className="push"/><button className="primary" disabled={!!busy} onClick={save}><LockKeyhole/>{busy||'Save privately'}</button></div>}
    </>}
    {error&&<div role="alert" className="notice"><AlertCircle/>{error}</div>}
  </Dialog>
}
