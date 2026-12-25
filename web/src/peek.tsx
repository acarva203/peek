'use client'
import {platform} from './platform'
import {useEffect,useState,useCallback,useMemo,useRef} from 'react'
import {Camera,Bell,Images,Sun,Clock3,Settings2,HelpCircle,Check,ChevronLeft,ChevronRight,CalendarDays,ArrowLeftRight,Grid2X2,Rows2,LockKeyhole,Star,Download,Trash2,PenLine,Timer,Maximize2,Monitor,MonitorSmartphone,ChevronDown,SlidersHorizontal,X,CloudSun,AlertCircle,Heart,Info,Laptop,Calendar,CheckCircle2} from 'lucide-react'
import {type Post,windowEnd,timeText,localDay,lateness} from './model'
import {lock,lockTab,photo} from './request'
import {Dialog,Picture,Photo,request} from './ui'

import {examples} from './examples'
import {Capture} from './capture'
type Panel='capture'|'help'|'settings'|'reminders'|'memory'|null
const shortTime=(t:number)=>new Date(t).toLocaleTimeString('en-US',{hour:'numeric',minute:'2-digit'})
const dateText=(t:number)=>new Date(t).toLocaleDateString('en-US',{weekday:'long',month:'short',day:'numeric'})
const monthText=(t:number)=>new Date(t).toLocaleDateString('en-US',{month:'long',year:'numeric'})
function stamp(p:Post){
  return <span className="metadata"><time>{shortTime(p.taken)}</time><span className="dot"/>{lateness(p.late)}</span>
}
function Month({posts,now,open}:{posts:Post[];now:number;open:(p:Post)=>void}){
  const [month,setMonth]=useState(()=>{const d=new Date(now);d.setDate(1);return d})
  const slots=Array.from({length:new Date(month.getFullYear(),month.getMonth()+1,0).getDate()},(_,i)=>i+1)
  const shift=(i:number)=>setMonth(new Date(month.getFullYear(),month.getMonth()+i,1))
  const index=new Map(posts.map(p=>[p.day,p]))
  return <section className="calendar">
    <div className="monthTitle"><button aria-label="Previous month" className="iconButton" onClick={()=>shift(-1)}><ChevronLeft/></button><h3>{monthText(+month)}</h3>
    <button aria-label="Next month" className="iconButton" disabled={monthText(now)===monthText(+month)} onClick={()=>shift(1)}><ChevronRight/></button></div>
    <div className="days">
      {['Sun','Mon','Tue','Wed','Thu','Fri','Sat'].map(d=><strong key={d}>{d}</strong>)}
      {Array.from({length:month.getDay()},(_,i)=><span key={'off'+i}/>)}
      {slots.map(d=>{
        const day=localDay(+new Date(month.getFullYear(),month.getMonth(),d))
        const p=index.get(day)
        return p?<button key={day} title={p.caption||dateText(p.taken)} className="day filled" onClick={()=>open(p)}><Photo loading="lazy" src={p.screen} alt=""/><span>{d}</span><Photo loading="lazy" src={p.face} alt={dateText(p.taken)}/></button>:<span key={day} className={'day'+(localDay(now)===day?' current':'')}><span>{d}</span></span>
      })}
    </div>
  </section>
}
function Memory({post,close,update,remove}:{post:Post;close:()=>void;update:(p:Post)=>void;remove:(p:Post)=>void}){
  const [mode,setMode]=useState<'view'|'edit'|'delete'>('view')
  const [text,setText]=useState(post.caption),[busy,setBusy]=useState(false),[error,setError]=useState('')
  async function download(src:string,kind:string){
    setBusy(true);setError('')
    try{
      const image=await photo(src)
      const a=document.createElement('a')
      const url=URL.createObjectURL(image)
      a.href=url;a.download='Peek-'+post.day+'-'+kind+'.jpg'
      const clear=()=>{URL.revokeObjectURL(url);window.removeEventListener('peek-lock',clear)}
      window.addEventListener('peek-lock',clear)
      window.setTimeout(clear,3000)
      a.click()
    }catch(e){setError((e as Error).message)}
    finally{setBusy(false)}
  }
  async function modify(action:string){
    if(post.demo)return
    setBusy(true);setError('')
    try{
      const res=await request('',{id:post.id,action,caption:text,favorite:!post.favorite})
      if(action==='delete'){remove(post);return}
      update(res);setMode('view')
    }catch(e){setError((e as Error).message)}
    finally{setBusy(false)}
  }
  return <Dialog title={post.demo?'Example Peek':'Your Peek'} close={()=>{if(!busy)close()}} wide className="viewer">
    <h2>{post.demo?'Example Peek':new Date(post.day+'T12:00').toLocaleDateString('en-US',{weekday:'long',month:'long',day:'numeric'})}</h2>
    {stamp(post)}
    <Picture screen={post.screen} face={post.face} large/>
    {mode==='view'&&<>{post.caption&&<p className="memoryCaption">{post.caption}</p>}
    {post.legacy&&<p className="privacyNote">This older memory isn’t encrypted yet. Open Settings to protect it.</p>}
    {post.demo?<p className="hint"><Info/>This is a sample. Click the inset to switch photos. <a href="/examples/credits.txt" target="_blank" rel="noreferrer">Photo credits</a></p>:<>
    <div className="actionRow wrap">
      <button disabled={busy} className={'iconButton'+(post.favorite?' loved':'')} onClick={()=>modify('favorite')} title={post.favorite?'Remove from favorites':'Add to favorites'} aria-label={post.favorite?'Remove from favorites':'Add to favorites'}><Heart fill={post.favorite?'currentColor':'none'}/></button>
      <button className="textButton" disabled={busy} onClick={()=>setMode('edit')}><PenLine/> {post.caption?'Edit caption':'Add caption'}</button><span className="push"/>
      <button disabled={busy} className="secondary" onClick={()=>download(post.screen,'screen')}><Download/>Screen</button>
      <button disabled={busy} className="secondary" onClick={()=>download(post.face,'selfie')}><Download/>Selfie</button>
      <button className="iconButton delete" title="Delete Peek" aria-label="Delete Peek" onClick={()=>setMode('delete')}><Trash2/></button>
    </div></>}
    </>}
    {mode==='edit'&&<form onSubmit={e=>{e.preventDefault();void modify('caption')}}><input autoFocus className="captionInput" aria-label="Caption" placeholder="Add a caption" maxLength={180} value={text} onChange={e=>setText(e.target.value)}/><div className="actionRow"><span className="push"/><button type="button" className="secondary" onClick={()=>{setText(post.caption);setMode('view')}}>Cancel</button><button disabled={busy} className="primary">Save</button></div></form>}
    {mode==='delete'&&<div className="actionRow wrap"><strong>Remove both photos and the caption? Exports and backups will remain.</strong><span className="push"/><button className="secondary" onClick={()=>setMode('view')}>Cancel</button><button disabled={busy} className="danger" onClick={()=>modify('delete')}>Delete from Peek</button></div>}
    {error&&<p role="alert">{error}</p>}
  </Dialog>
}

function Protection({posts,refresh}:{posts:Post[],refresh:()=>Promise<void>}){
  const [confirm,setConfirm]=useState(false)
  const [progress,setProgress]=useState('')
  const [error,setError]=useState('')
  const older=posts.filter(p=>p.legacy)
  async function protect(){
    setError('')
    try{
      for(const [i,post] of older.entries()){
        setProgress('Encrypting '+(i+1)+' of '+older.length+'…')
        await request('',{action:'protect',id:post.id})
      }
      setConfirm(false)
    }catch{setError('Upgrade paused. Check free space and account access, then try again.')}
    finally{await refresh();setProgress('')}
  }
  return <>
    <div className="settingRow"><LockKeyhole/><div><strong>Local encryption</strong>
      <p>New memories use your {platform.computer==='Mac'?'Mac login Keychain':'Windows account'}. Export copies before moving to another computer. Exports are ordinary JPEGs.</p>
      {older.length>0&&<p>{older.length===1?'One older memory needs encryption.':older.length+' older memories need encryption.'}</p>}
    </div></div>
    {older.length>0&&(!confirm?
      <button className="secondary" onClick={()=>setConfirm(true)}>Encrypt older memories</button>:
      <><p className="privacyNote">Keep a secure backup first. Peek will verify each encrypted copy before removing the original files. Older app versions can’t open encrypted memories.</p>
      <div className="actionRow"><button disabled={!!progress} onClick={()=>setConfirm(false)} className="secondary">Cancel</button>
      <button disabled={!!progress} className="primary" onClick={protect}>{progress||'Encrypt on this device'}</button></div></>)}
    {error&&<p role="alert">{error}</p>}
  </>
}

export default function Peek(){
  const [posts,setPosts]=useState<Post[]>([]),[loaded,setLoaded]=useState(false),[error,setError]=useState('')
  const [now,setNow]=useState(0),[ring,setRing]=useState(0),[panel,setPanel]=useState<Panel>(null)
  const [active,setActive]=useState<Post|null>(null),[page,setPage]=useState<'today'|'memories'>('today')
  const [single,setSingle]=useState(false),[calendar,setCalendar]=useState(true),[favorites,setFavorites]=useState(false)
  const [hideDemo,setHideDemo]=useState(false),[toast,setToast]=useState(''),[sound,setSound]=useState(false)
  const toastTimer=useRef<number|undefined>(undefined)
  const today=now?localDay(now):''
  const saved=posts.find(p=>p.day===today)
  const showToast=useCallback((s:string)=>{setToast(s);clearTimeout(toastTimer.current);toastTimer.current=window.setTimeout(()=>setToast(''),3500)},[])
  const refresh=useCallback(async()=>{

    try{
      const res=await request<{posts:Post[]}>()
      setPosts(res.posts);setError('')
    }catch(e){setError((e as Error).message)}
    finally{setLoaded(true)}
  },[])
  useEffect(()=>{
    setPage(location.hash==='#memories'?'memories':'today')
    setSingle(localStorage.getItem('peek.view')==='single')
    setHideDemo(localStorage.getItem('peek.hideDemo')==='true')
    setSound(localStorage.getItem('peek.sound')==='true')
    let alive=true, previousDay='', lastRing=-1, wasSaved=false
    let generation=0
    const update=async()=>{
      const check=generation
      try{
        const data=await request<{day:string;ring:number;saved:boolean}>('/prompt')
        if(!alive||check!==generation)return
        if(!document.hidden)document.documentElement.classList.remove('covered')
        if(previousDay!==data.day||data.saved!==wasSaved)await refresh()
        if(lastRing===0 && data.ring && !data.saved && Date.now()-data.ring<7000){
          showToast('Time to Peek! You have two minutes.')
          if(localStorage.getItem('peek.sound')==='true')void playChime()
        }
        previousDay=data.day;wasSaved=data.saved;lastRing=data.ring
        setRing(data.ring)
      }catch{if(alive)lock()}
    }
    const updateTime=()=>setNow(Date.now())
    const onFocus=()=>{
      generation++
      if(document.hidden)document.documentElement.classList.add('covered')
      updateTime();void update()
      if(!document.hidden)void refresh()
    }
    const onHash=()=>setPage(location.hash==='#memories'?'memories':'today')
    updateTime();void update()
    const timer=setInterval(updateTime,1000)
    const status=setInterval(update,2000)
    window.addEventListener('hashchange',onHash)
    document.addEventListener('visibilitychange',onFocus)
    return()=>{alive=false;clearInterval(timer);clearInterval(status);clearTimeout(toastTimer.current);window.removeEventListener('hashchange',onHash);document.removeEventListener('visibilitychange',onFocus)}
  },[refresh,showToast])
  const samples=useMemo(()=>examples(today?new Date(today+'T12:00').getTime():Date.now()),[today])
  const demo=loaded&&page==='today'&&!posts.length&&!hideDemo&&!error
  const cards=demo?samples:page==='today'?posts.slice(0,4):favorites?posts.filter(p=>p.favorite):posts
  const left=ring?windowEnd(ring)-now:0
  const live=left>0
  const show=(p:Post)=>{setActive(p);setPanel('memory')}
  function change(newPage:'today'|'memories'){
    window.location.hash=newPage;setPage(newPage);setFavorites(false);window.scrollTo({top:0})
  }
  async function start(){
    if(saved){show(saved);return}
    if(!ring){
      try{
        const answer=await request<{ring:number;saved:boolean}>('/prompt',{action:'start'})
        if(answer.saved){await refresh();return}
        setRing(answer.ring)
      }catch(err){showToast((err as Error).message);return}
    }
    setPanel('capture')
  }
  function setView(single:boolean){setSingle(single);localStorage.setItem('peek.view',single?'single':'grid')}
  function exampleToggle(){setHideDemo(!hideDemo);localStorage.setItem('peek.hideDemo',String(!hideDemo))}
  function close(){setPanel(null);setActive(null)}
  function savedPost(post:Post){setPosts(list=>[post,...list.filter(p=>p.id!==post.id)]);close();showToast('Saved privately on this '+platform.computer+'.')}
  function updated(post:Post){setPosts(list=>list.map(p=>p.id===post.id?post:p));setActive(post)}
  function remove(post:Post){setPosts(list=>list.filter(p=>p.id!==post.id));close();showToast('Peek deleted.')}
  return <>
    <header className="top"><div className="shell bar">
      <a className="brand" href="#today" onClick={()=>change('today')} aria-label="Peek home"><img src="/favicon.svg" alt=""/>peek</a>
      <nav aria-label="Main">
        <button onClick={()=>change('today')} aria-current={page==='today'?'page':undefined}><Sun/>Today</button>
        <button onClick={()=>change('memories')} aria-current={page==='memories'?'page':undefined}><Images/>Memories</button>
      </nav>
      <div className="tools">
        <button className="iconButton" aria-label="Daily reminders" title="Daily reminders" onClick={()=>setPanel('reminders')}><Bell/>{live&&!saved&&<i/>}</button>
        <button className="iconButton" aria-label="Settings" title="Settings" onClick={()=>setPanel('settings')}><Settings2/></button>
      </div>
    </div></header>
    <main className="shell">
    {page==='today'?<>
      <section className="hero">
        <div className="heroArt" aria-hidden="true"/><div className="lead">
          <div className="titleRow">
            <h1>{saved?'Peek saved!':!ring?'Today’s Peek':live?'Time to Peek!':'Still time to Peek'}</h1>
          </div>
          <p>{saved?'Your screen and selfie are saved on this '+platform.computer+'.':!ring?'You’ll get a surprise while your '+platform.computer+' is open.':live?'Your screen and a selfie, in one shot.':'The two minutes are up. Late Peeks are welcome.'}</p>
          <div className="leadActions">
            <button className="primary take" onClick={start} disabled={!loaded||!!error}>{saved?<Images/>:<Camera/>}{saved?'View your Peek':!ring?'Start early':live?'Take a Peek':'Take a late Peek'}</button>
            {live&&!saved&&<span className="clock" role="timer" aria-label={'Time remaining '+timeText(left)}><Timer/>{timeText(left)}</span>}
            {saved&&<span className="clock small"><CheckCircle2/>{lateness(saved.late)}</span>}
          </div>
        </div>
        <button className="heroHelp iconButton" onClick={()=>setPanel('help')} title="How Peek works" aria-label="How Peek works"><HelpCircle/></button>
      </section>
    </>:<div className="archiveHead"><div><h1>Memories</h1><p><LockKeyhole size={16}/> Stored on this {platform.computer}.</p></div>
      {loaded&&!saved&&<button className="primary" onClick={start} disabled={!!error}><Camera/>Take a Peek</button>}</div>}
    {error&&<div role="alert" className="notice"><AlertCircle/>{error}<button className="textButton" onClick={refresh}>Retry</button></div>}
    {loaded&&!error?<section className={'gallery '+(page==='memories'?'archive':'')}>
      <div className="sectionHead">
        {page==='today'?<div className="sectionTitle"><h2>{demo?'Example Peeks':cards.length===1&&saved?'Today’s memory':'Recent Peeks'}</h2>{demo&&<button className="tiny" aria-label="About example Peeks" title="About example Peeks" onClick={()=>setPanel('help')}><Info/></button>}</div>:
          <div className="filters">
            <button aria-pressed={!favorites} onClick={()=>setFavorites(false)}>All Peeks</button>
            <button aria-pressed={favorites} onClick={()=>setFavorites(true)}><Heart/>Favorites</button>
          </div>}
        <div className="viewControl" hidden={page==='today'&&cards.length<2}>
          {page==='memories'?<>
            <button aria-pressed={calendar} title="Calendar" aria-label="Calendar" onClick={()=>setCalendar(true)}><CalendarDays/></button>
            <button aria-pressed={!calendar} title="Grid" aria-label="Grid" onClick={()=>setCalendar(false)}><Grid2X2/></button>
          </>:<>
            <button aria-pressed={!single} title="Grid view" aria-label="Grid view" onClick={()=>setView(false)}><Grid2X2/></button>
            <button aria-pressed={single} title="List view" aria-label="List view" onClick={()=>setView(true)}><Rows2/></button>
          </>}
        </div>
      </div>
      {page==='memories'&&calendar?<Month posts={cards} now={now} open={show}/>:cards.length?
        <div className={'cards'+(page==='today'&&cards.length===1?' only':single&&page==='today'?' single':'')}>{cards.map(p=><article key={p.id} className="card">
          <Picture face={p.face} screen={p.screen} open={()=>show(p)}/>
          <div className="cardBottom">
            <button className="cardText" onClick={()=>show(p)}>
              <strong>{p.demo?p.caption:p.day===today?'Today':dateText(+new Date(p.day+'T12:00'))}</strong>{stamp(p)}
              {!p.demo&&p.caption&&<span className="summaryCaption">{p.caption}</span>}
            </button>
            {!p.demo?<button className={'iconButton love'+(p.favorite?' loved':'')} title={p.favorite?'Remove from favorites':'Add to favorites'} aria-label={p.favorite?'Remove from favorites':'Add to favorites'} onClick={async()=>{try{const res=await request('',{id:p.id,action:'favorite',favorite:!p.favorite});setPosts(a=>a.map(q=>p.id===q.id?res:q))}catch(err){showToast((err as Error).message)}}}><Heart fill={p.favorite?'currentColor':'none'}/></button>:
              <button className="iconButton expandButton" aria-label={'Expand '+p.caption} title="Expand example" onClick={()=>show(p)}><Maximize2/></button>}
          </div>
        </article>)}</div>:<div className="empty"><img alt="" src="/laptop.svg"/><h3>{favorites?'No favorites yet':'Your first Peek goes here'}</h3><p>{favorites?'Tap the heart on a memory to find it here.':'Capture your laptop screen and a selfie to start your private collection.'}</p></div>}
       {page==='memories'&&calendar&&cards.length===0&&<p className="centerNote">{favorites?'Tap the heart on a memory to add it to your favorites.':'Your first saved Peek will appear on the calendar.'}</p>}
    </section>:!error?<div className="skeleton" aria-label="Loading your memories"/>:null}
    <footer><span><LockKeyhole/>Only on this {platform.computer}</span>{demo?<button onClick={exampleToggle}>Hide examples</button>:<button onClick={()=>setPanel('help')}>How it works</button>}</footer>
    </main>
    {toast&&!panel&&<div role="status" className="toast">{toast}</div>}
    {panel==='capture'&&<Capture ring={ring} now={now} onClose={close} onSave={savedPost}/>}
    {panel==='memory'&&active&&<Memory post={active} close={close} update={updated} remove={remove}/>}
    {panel==='reminders'&&<Dialog title="Daily reminders" close={close}>
      <h2>Daily reminders</h2>
      <p>{saved?'You’re all set for today.':live?'Your two-minute window is open.':ring?'Today’s window has passed. You can still take a late Peek.':'Today’s surprise hasn’t arrived yet.'}</p>
      <div className="settingRow"><Laptop/><div><strong>Run Peek in the {platform.menu}</strong><p>Peek waits for an open lid, an unlocked screen and recent activity. You’ll get one prompt a day, even with the browser closed. {platform.reminders}</p></div></div>
      <div className="settingRow"><Sun/><div><strong>Surprise window</strong><p>Peek picks a time between 9 AM and 8:30 PM. If you’re away, it waits until you’re back. Use the laptop icon in the {platform.menu} to pause reminders or turn on Open at Login.</p></div></div>
      <button className="settingRow switchRow" role="switch" aria-checked={sound} onClick={()=>{localStorage.setItem('peek.sound',String(!sound));setSound(!sound);if(!sound)void playChime()}}><Bell/><strong>Browser chime</strong><span className="switch"/></button>
      <button className="primary full" onClick={close}>Done</button>
    </Dialog>}
    {panel==='settings'&&<Dialog title="Settings" close={close}>
      <h2>Settings</h2>
      <Protection posts={posts} refresh={refresh}/>
      <button className="settingRow" onClick={()=>setPanel('reminders')}><Bell/><strong>Daily reminders</strong><ChevronRight/></button>
      <button className="settingRow switchRow" role="switch" aria-checked={!hideDemo} onClick={exampleToggle}><Images/><div><strong>Show examples</strong><p>Only while your archive is empty.</p></div><span className="switch"/></button>
      <button className="settingRow" onClick={()=>setPanel('help')}><HelpCircle/><strong>How Peek works</strong><ChevronRight/></button>
      <div className="settingRow"><LockKeyhole/><div><strong>Private to you</strong><p>Everything is stored on this {platform.computer}. Use the laptop icon in your {platform.menu} and choose {platform.archive} to see the files.</p></div></div>
      <button className="secondary" onClick={lockTab}>Lock this tab</button>
      <a className="textButton" target="_blank" rel="noreferrer" href="/examples/credits.txt">CC0 photo credits</a>
    </Dialog>}
    {panel==='help'&&<Dialog title="How Peek works" close={close}>
      <h2>How Peek works</h2>
      <div className="settingRow"><Timer/><div><strong>One surprise a day</strong><p>You have two minutes from the prompt. Miss it and you can still take a late Peek.</p></div></div>
      <div className="settingRow"><Camera/><div><strong>Two photos together</strong><p>Choose a window, tab or screen and allow your webcam. Capture both at once, then review or retake them.</p></div></div>
      <div className="settingRow"><ArrowLeftRight/><div><strong>Swap the view</strong><p>Click the small photo to make it the main one. Try it with an example before you save your first Peek.</p></div></div>
      <div className="settingRow"><LockKeyhole/><div><strong>Your private memories</strong><p>Your photos stay on this {platform.computer}. You can download a copy or delete any saved Peek from Memories.</p></div></div>
      <button className="primary full" onClick={close}>Got it</button>
    </Dialog>}
  </>
}
async function playChime(){
  try{
    const a=new AudioContext()
    for(const [i,hz] of [659.25,880].entries()){
      const oscillator=a.createOscillator(),g=a.createGain()
      oscillator.type='sine';oscillator.frequency.value=hz
      const t=a.currentTime+i*.12
      g.gain.setValueAtTime(.001,t);g.gain.exponentialRampToValueAtTime(.07,t+.012);g.gain.exponentialRampToValueAtTime(.001,t+.27)
      oscillator.connect(g);g.connect(a.destination);oscillator.start(t);oscillator.stop(t+.3)
    }
    setTimeout(()=>a.close(),800)
  }catch{}
}
