// One behavioral regression per fresh process. A mutant only counts if the
// generated suite passes against the same adapter with mutation disabled.
module.exports = {
  'lost failure': `if (lost(false)) return true`,
  'lost pass': `if (lost(true)) return true`,
  'new coverage': `if (extra) return false`,
  'reordered evidence': `if (ok && JSON.stringify(x.initial.stock)!==JSON.stringify(y.initial.stock)) return false`,
  'stale success': `if ([a,b].some(r => r?.status === 'cancelled')) return true`,
  'overlapping times': `if (a?.ended > b?.started && a?.started < b?.started) return true`,
  'duplicate firing': `if (x?.fired?.length > new Set(x.fired).size) return true`,
  'unhealthy runner': `if ([x,y].some(r=>r && r.health !== 'ok')) return true`,
  'conflicting IDs': `return impl.repairPairs([...new Map(rows.map(r=>[r?.config?.id,r])).values()])`,
  'greedy assignment': `const sorted = rows.filter(r=>r?.config?.id).sort((a,b)=>a.config.id < b.config.id ? -1 : 1)
    const result=[], used=new Set()
    for(const a of sorted) for(const b of sorted) if(!used.has(a.config.id) && !used.has(b.config.id) && impl.verified(a,b)){
      result.push([a.config.id,b.config.id]);used.add(a.config.id);used.add(b.config.id)
    }
    return result`,
  'tie break': `const pairs=impl.repairPairs(rows)
    const index=new Map(rows.map(r=>[r?.config?.id,r]))
    for(let i=0;i<pairs.length;i++) for(let j=i+1;j<pairs.length;j++){
      const [a,x]=pairs[i], [b,y]=pairs[j]
      if(impl.verified(index.get(a),index.get(y)) && impl.verified(index.get(b),index.get(x))){
        pairs[i]=[a,y];pairs[j]=[b,x];return pairs
      }
    }
    return pairs`,
  'mutation of history': `const result=impl.repairPairs(rows);rows.reverse();return result`,
}
