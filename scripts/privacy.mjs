import { chromium } from 'playwright-core'
import { spawn } from 'node:child_process'
import { mkdtemp, readFile, rm } from 'node:fs/promises'
import { tmpdir } from 'node:os'
import { setTimeout as wait } from 'node:timers/promises'
import { resolve, join } from 'node:path'
import assert from 'node:assert/strict'
const out=await mkdtemp(join(tmpdir(),'peek-app-test-'))
const fixture=spawn('build/PeekTests',[resolve(process.argv[2]||'build/www'),out],{stdio:'inherit'})
let browser
try{
 let url
 for(let i=0;i<80&&!url;i++){try{url=await readFile(join(out,'url'),'utf8')}catch{await wait(100)}}
 assert(url,'Fixture failed')
 browser=await chromium.launch({executablePath:'/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',headless:true,args:['--disable-background-networking','--no-first-run','--disable-sync','--disable-extensions']})
 const page=await browser.newPage({viewport:{width:1190,height:940},deviceScaleFactor:1,acceptDownloads:true})
 page.setDefaultTimeout(12000)
 const errors=[]
 page.on('pageerror',e=>errors.push(e.message))
 await page.route('**/*',route=>{let q=new URL(route.request().url());if(q.origin===new URL(url).origin||['data:','blob:'].includes(q.protocol))return route.continue();errors.push('external request');return route.abort()})
 await page.addInitScript(()=>{
   window.captured=[]
   // Trigger just the preview deadline without delaying CI for three minutes.
   const timer = window.setTimeout.bind(window)
   window.setTimeout=(fn,ms,...args)=>{
     if(ms===180000)window.expirePreview=fn
     return timer(fn,ms,...args)
   }
   async function video(type){
     if(window.deny===type)throw new DOMException('Declined','NotAllowedError')
     const canvas=document.createElement('canvas')
     canvas.width=640;canvas.height=400
     const c=canvas.getContext('2d')
     c.fillStyle=type==='camera'?'#fdb879':'#467dd7';c.fillRect(0,0,640,400)
     c.fillStyle='#222';c.font='bold 32px sans-serif';c.fillText(type,40,80)
     const captured=canvas.captureStream(10)
     window.captured.push(captured)
     return captured
   }
   Object.defineProperty(navigator.mediaDevices,'getDisplayMedia',{value:()=>video('screen')})
   Object.defineProperty(navigator.mediaDevices,'getUserMedia',{value:()=>window.pending?new Promise(resolve=>{window.grant=()=>resolve(video('camera'))}):video('camera')})
 })
 await page.goto(url)
 const button=name=>page.getByRole('button',{name,exact:true})
 const click=name=>button(name).click()
 const stopped=async()=>assert(await page.evaluate(()=>window.captured.every(v=>v.getTracks().every(t=>t.readyState==='ended'))))
 await page.getByText('Example Peeks',{exact:true}).waitFor()
 await page.evaluate(async()=>{await document.fonts.ready; await Promise.all([...document.images].map(i=>i.decode()))})
 assert.equal(await page.evaluate(()=>window.captured.length),0)

 await page.locator('.take').click()
 const choose=()=>page.locator('.setupActions button.primary').click()
 for (const which of ['screen','camera']){
   await page.evaluate(x=>window.deny=x,which)
   await choose()
   await page.locator('dialog [role=alert]').waitFor()
   await stopped()
 }
 await page.evaluate(()=>{window.deny=null;window.pending=true})
 await choose()
 await page.waitForFunction(()=>!!window.grant)
 await page.evaluate(()=>window.expirePreview())
 await stopped()
 await page.evaluate(()=>{window.grant();window.pending=false})
 await page.waitForFunction(()=>window.captured.every(v=>v.getTracks().every(t=>t.readyState==='ended')))
 await choose()
 await click('Capture both')
 await button('Retake').waitFor()
 await stopped()
 await click('Retake')
 await choose()
 await click('Capture both')
 await page.getByLabel('Caption',{exact:true}).fill('Beta sample')
 await click('Save privately')
 await page.getByText('Peek saved!',{exact:true}).waitFor()
 await stopped()
 for(let i=0;i<3;i++){
   await page.reload()
   await button('View your Peek').waitFor().catch(async err=>{
     console.error('Reload state',await page.evaluate(()=>({
       heading:document.querySelector('h1')?.textContent,
       session:!!sessionStorage.getItem('peek.session'),hidden:document.hidden,
       covered:document.documentElement.classList.contains('covered'),
       error:document.querySelector('[role=alert]')?.textContent
     })))
     throw err
   })
 }
 await click('View your Peek')
 await page.waitForFunction(()=>[...document.querySelectorAll('dialog img')].every(i=>i.src.startsWith('blob:')&&i.naturalWidth>0))
 await page.locator('dialog [aria-label="Swap screen and selfie"]').click()
 await click('Edit caption')
 await page.getByLabel('Caption',{exact:true}).fill('Checked')
 await click('Save')
 await page.locator('.memoryCaption').filter({hasText:'Checked'}).waitFor()
 for(const name of ['Screen','Selfie']){
   const [dl]=await Promise.all([page.waitForEvent('download'),button(name).click()])
   const bytes=await readFile(await dl.path())
   assert(bytes.length>100&&bytes[0]===255&&bytes[1]===216)
 }
 await click('Delete Peek')
 await click('Delete from Peek')
 await page.getByText('Example Peeks',{exact:true}).waitFor()
 // A failure of the desktop heartbeat must close the actual preview.
 await page.locator('.take').click()
 await choose()
 await button('Capture both').waitFor()
 fixture.kill()
 await page.getByRole('heading',{name:'Peek is locked'}).waitFor()
 await stopped()
 assert.equal(await page.locator('dialog,video,.memoryCaption').count(),0)
 assert.equal(await page.evaluate(()=>sessionStorage.getItem('peek.session')),null)
 assert.equal(errors.length,0,errors.join(' '))
 console.log('PASS | consent, timeout, late permission, retake, save, reload, edit, exports, delete, host exit')
}finally{
 if(browser)await browser.close()
 fixture.kill()
 await rm(out,{recursive:true,force:true})
}
