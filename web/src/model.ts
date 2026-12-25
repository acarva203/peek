export interface Post {
  id: string;
  day: string;
  taken: number;
  late: number;
  caption: string;
  screen: string;
  face: string;
  legacy?: boolean;
  demo?: boolean;
  favorite: boolean;
}
export type Draft = {screen:Blob;face:Blob;taken:number;late:number;caption:string;day:string}
export function localDay(t:number) {
  const d = new Date(t)
  return [d.getFullYear(),String(d.getMonth()+1).padStart(2,'0'), String(d.getDate()).padStart(2,'0')].join('-')
}
export function timeText(ms:number){
  const seconds = Math.max(0, Math.ceil(ms/1000))
  return String(Math.floor(seconds/60)).padStart(2,"0")+":"+String(seconds%60).padStart(2,"0")
}
export function lateness(ms:number){
  if(ms<=0) return 'On time'
  const m=Math.max(1, Math.ceil(ms/60000))
  return m<60 ? m+'m late' : Math.floor(m/60)+'h late'
}
export function windowEnd(ring:number){return ring + 120000}
export function lateBy(taken:number,ring:number){return Math.max(0,taken-windowEnd(ring))}
