// Public metadata only. Signed CDN links are obtained by each client directly from HG.
const launcher = 'https://launcher.hypergryph.com/api/launcher/get_latest?'
const packages = 'https://launcher.hypergryph.com/api/proxy/batch_proxy'
export async function catalog(channel, request = fetch) {
  const c = channel === 'official' ? '1' : '2'
  const query = c === '1' ? 'appcode=abYeZZ16BPluCFyT&channel=1' :
    'appcode=RhAij5MdwvTWpQ8N&channel=2&sub_channel=2&target_app=EndField'
  const game = {appcode:'6LL0KJuqHBVz33WK',channel:c,sub_channel:c,version:'0.0.0',launcher_appcode:'abYeZZ16BPluCFyT'}
  const [a,b] = await Promise.all([request(launcher+query),request(packages,{
    method:'POST',headers:{'content-type':'application/json'},
    body:JSON.stringify({seq:'5',proxy_reqs:[{kind:'get_latest_game',get_latest_game_req:game}]})
  })])
  if (!a.ok || !b.ok) throw Error('upstream')
  const l = await a.json()
  const g = (await b.json()).proxy_rsps[0].get_latest_game_rsp
  const bytes = g.pkg.packs.reduce((sum,p) => sum + Number(p.package_size),0)
  if (![l.version,g.version].every(v=>/^\d+\.\d+\.\d+$/.test(v)) || !Number.isSafeInteger(bytes) || bytes<1) throw Error('format')
  return {schema:1,channel,launcher:l.version,game:g.version,bytes,parts:g.pkg.packs.length}
}
export async function releases(request=fetch) {
  const response = await request("https://api.github.com/repos/LaokeQwQ/QuartzField/releases?per_page=10", {
    headers: {"User-Agent":"QuartzField-ReleaseCatalog","Accept":"application/vnd.github+json"}
  })
  if (!response.ok) throw Error("github")
  const list=await response.json()
  if(!Array.isArray(list)) throw Error("format")
  return list.filter(r => !r.draft && /^v[0-9]+[.][0-9]+[.][0-9]+(-[a-zA-Z0-9.-]+)?$/.test(r.tag_name)).map(r => ({
    tag_name:r.tag_name, draft:false,
    assets:r.assets.filter(a=> a.name === "QuartzField-"+r.tag_name.slice(1)+"-arm64.dmg" &&
      a.browser_download_url === "https://github.com/LaokeQwQ/QuartzField/releases/download/"+r.tag_name+"/"+a.name &&
      /^sha256:[0-9a-f]{64}$/.test(a.digest)).map(({name,digest,browser_download_url})=>({name,digest,browser_download_url}))
  })).filter(r=>r.assets.length===1)
}
export default {
  async fetch(req,env,ctx) {
    const u = new URL(req.url)
    const path = u.pathname.match(/^\/v1\/(official|bilibili|releases)$/)
    if (req.method !== 'GET' || !path || u.search) return new Response('Not found',{status:404})
    const cache = caches.default
    const key = new Request(u.origin+u.pathname)
    const hit = await cache.match(key)
    if (hit) return hit
    try {
      const r = Response.json(path[1] === "releases" ? await releases() : await catalog(path[1]),{headers:{'cache-control':'public,max-age=600'}})
      ctx.waitUntil(cache.put(key,r.clone()))
      return r
    } catch { return Response.json({error:'upstream unavailable'},{status:502}) }
  }
}
