import {createRoot} from 'react-dom/client'
import {LockKeyhole} from 'lucide-react'
import Peek from './peek'
import {platform} from './platform'
import {connect,lock} from './request'
import './globals.css'

const root=createRoot(document.getElementById('root')!)
function locked(){
  document.documentElement.classList.remove('covered')
  root.render(<main className="locked">
    <LockKeyhole size={34}/><h1>Peek is locked</h1>
    <p>Open Peek from the laptop icon in your {platform.menu} to start a new session.</p>
  </main>)
}
window.addEventListener('peek-lock',locked)
window.addEventListener('pagehide',()=>{document.documentElement.classList.add('covered')})
window.addEventListener('pageshow',event=>{if(event.persisted)lock()})
const start=new URLSearchParams(location.hash.slice(1))
const grant=start.get('open')
if(grant)history.replaceState(null,'',start.get('view')==='memories'?'/#memories':'/')
connect(grant).then(()=>root.render(<Peek/>)).catch(lock)
