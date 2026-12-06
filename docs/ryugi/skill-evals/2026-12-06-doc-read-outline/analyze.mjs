
import fs from 'node:fs';
const dir='/tmp/docread-eval/runs';
const rows=[];
for (const f of fs.readdirSync(dir).filter(f=>f.endsWith('.jsonl')).sort()) {
  const uses=new Map(), res=new Map(); let result=null; const order=[]; const skills=[]; let denied=0;
  for (const l of fs.readFileSync(dir+'/'+f,'utf8').split('\n')) { if(!l) continue; let o; try{o=JSON.parse(l)}catch{continue}
    if (o.type==='result') result=o;
    const c=o.message?.content; if(!Array.isArray(c)) continue;
    for (const b of c) { if (b.type==='tool_use'){uses.set(b.id,b);order.push(b); if(b.name==='Skill') skills.push(b.input.skill);}
      if (b.type==='tool_result'){ const t=typeof b.content==='string'?b.content:(b.content||[]).map(x=>x.text||'').join(''); res.set(b.tool_use_id,{len:t.length, err:b.is_error, t}); if (b.is_error && /permission|denied|not allowed|requires approval/i.test(t)) denied++; } } }
  let raw=0, rawChars=0, get=0, getDetail=0, getChars=0, spec=0; const rawList=[], deniedList=[];
  for (const b of order) { const cmd=b.name==='Bash'?b.input.command:''; const fp=b.input?.file_path||b.input?.path||''; const r=res.get(b.id)||{len:0};
    if (r.err && /permission|denied|not allowed|requires approval/i.test(r.t||'')) deniedList.push((cmd||b.name+' '+fp).slice(0,90));
    if ((b.name==='Read' && /doc\.xml$/.test(fp)) || (b.name==='Grep' && /doc\.xml|artifacts\/document/.test(fp+JSON.stringify(b.input))) || (/doc\.xml/.test(cmd) && !/\bget\b/.test(cmd))) { raw++; rawChars+=r.len; rawList.push((cmd||b.name+' '+fp).replace(/\/tmp\/docread-proj\//g,'').slice(0,100)); }
    if (/\bget\b[^\n]*--artifact[= ]document\//.test(cmd)) { get++; if (/--detail/.test(cmd)) getDetail++; getChars+=r.len; }
    if ((b.name==='Read' && /specs\/.*\.md$/.test(fp)) || /specs\/[^ ]*\.md/.test(cmd)) spec++;
  }
  const u=result?.usage||{};
  rows.push({run:f.replace('.jsonl',''), tools:order.length, raw, rawChars, get, getDetail, getChars, spec, skills:skills.join(','), turns:result?.num_turns, cost:result?.total_cost_usd?.toFixed(2), inTok: (u.input_tokens||0)+(u.cache_read_input_tokens||0)+(u.cache_creation_input_tokens||0), denied:deniedList.length, rawList, deniedList, final:(result?.result||'').slice(0,160)});
}
console.log(JSON.stringify(rows,null,1));
