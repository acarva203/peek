import {localDay,type Post} from './model'
export function examples(now:number):Post[]{
  return ['design','music'].map((name,i)=>{
    const d=new Date(now);d.setDate(d.getDate()-i-1)
    d.setHours(i?11:16,i?8:32,0,0)
    return {id:name,day:localDay(+d),taken:+d,caption:i?'Quiet mornings on repeat':'One more font change',late:i?420000:0,
      screen:'/examples/'+name+'.webp',face:'/examples/'+(i?'outdoors':'window')+'.jpg',demo:true,favorite:false}
  })
}
