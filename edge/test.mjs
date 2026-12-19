import {test} from 'node:test'
import assert from 'node:assert/strict'
import worker, {catalog} from './worker.mjs'
test('two channels, no links or secrets',async()=>{
  for (const lane of ['official','bilibili']) {
    const key=lane==='official'?'1':'2'
    const result=await catalog(lane,async(url,options)=>{
      if(!options) {
        assert.equal(new URL(url).searchParams.get('channel'),key)
        return Response.json({version:'1.7.4',zip_package_url:'private'})
      }
      assert.equal(JSON.parse(options.body).proxy_reqs[0].get_latest_game_req.channel,key)
      return Response.json({proxy_rsps:[{get_latest_game_rsp:{version:'1.7.2',pkg:{packs:[{url:'private',package_size:'45'}]}}}]})
    })
    assert.deepEqual(result,{channel:lane,launcher:'1.7.4',game:'1.7.2',bytes:45,parts:1,schema:1})
  }
})
test('no arbitrary proxy',async()=>{
  for(const p of ['/','/v1/other','/v1/official?target=test']) assert.equal((await worker.fetch(new Request('https://example.test'+p))).status,404)
})
import {releases} from './worker.mjs'
test('only release assets belonging to this repository',async()=>{
  const name='QuartzField-0.1.0-beta.1-arm64.dmg', tag_name='v0.1.0-beta.1'
  const asset={name,digest:'sha256:'+'d'.repeat(64),browser_download_url:'https://github.com/LaokeQwQ/QuartzField/releases/download/'+tag_name+'/'+name}
  const input=[
    {tag_name,draft:true,assets:[asset]},
    {tag_name,draft:false,assets:[{...asset,browser_download_url:'https://example.com/other.zip'}]},
    {tag_name,draft:false,assets:[asset],body:'extra'}
  ]
  assert.deepEqual(await releases(async()=>Response.json(input)),[{tag_name,draft:false,assets:[asset]}])
})
test('ZIP-only releases are not offered to DMG clients',async()=>{
  const tag_name='v0.1.0-beta.3', name='QuartzField-0.1.0-beta.3-arm64.zip'
  const asset={name,digest:'sha256:'+'a'.repeat(64),browser_download_url:'https://github.com/LaokeQwQ/QuartzField/releases/download/'+tag_name+'/'+name}
  assert.deepEqual(await releases(async()=>Response.json([{tag_name,draft:false,assets:[asset]}])),[])
})
