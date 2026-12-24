import {createRoot} from 'react-dom/client'
import Peek from './peek'
import './globals.css'
const start=new URLSearchParams(location.hash.slice(1))
if(start.has('open')){
  sessionStorage.setItem('peek.session',start.get('open')!)
  history.replaceState(null,'',start.get('view')==='memories'?'/#memories':'/')
}
createRoot(document.getElementById('root')!).render(<Peek/>)
