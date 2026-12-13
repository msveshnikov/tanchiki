// Run from the project root after release.ps1. The test only serves exported
// files on loopback. Both clients use the regular relay in an isolated queue.
const fs = require('node:fs')
const path = require('node:path')
const http = require('node:http')
const {spawn} = require('node:child_process')
const assert = require('node:assert/strict')
const queue = 'qa' + require('node:crypto').randomBytes(5).toString('hex')
const browser = process.env.CHROME || 'C:\\Program Files\\Google\\Chrome\\Application\\chrome.exe'
const flags = ['--', '--net-test', '--queue=' + queue]
const webHost = process.argv.includes('--web-host')
const html = fs.readFileSync('build/web/index.html','utf8')
  .replace('"args":[]', '"args":' + JSON.stringify([...flags,'--tank=2']))
  .replace('engine.startGame({', 'engine.startGame({ onPrint: line => fetch("/log",{method:"POST",body:String(line)}), onPrintError: line => fetch("/error",{method:"POST",body:String(line)}),')
assert(html.includes(queue) && html.includes('onPrint:'))
const clients = []
let launched = false
let done = false
let nativeExit = false
let webOffline = false
const results = {}
const mime = { '.js':'text/javascript', '.wasm':'application/wasm', '.png':'image/png', '.pck':'application/octet-stream' }
const server = http.createServer((req,res)=>{
  const name = req.url.split('?')[0]
  if (name === '/' && req.method === 'GET') {
    res.writeHead(200,{'Content-Type':'text/html;charset=utf-8'})
    return res.end(html)
  }
  if (req.method === 'POST' && ['/log','/error'].includes(name)) {
    let line = ''
    req.on('data', data => { if(line.length < 2048) line += data })
    req.on('end',()=>{
      res.end()
      console.log('Web',line.trim())
      if (line.includes('AUTOTEST DISCONNECTED')) return finish(new Error('Web disconnected'))
      if (webHost && line.includes('AUTOTEST Searching')) setTimeout(runNative,600)
      if (line.includes('AUTOTEST END')) results.web = line
      if (line.includes('AUTOTEST OFFLINE false 0')) webOffline = true
      check()
    })
    return
  }
  if (/^\/index[\w.-]+$/.test(name) && fs.existsSync('build/web'+name)) {
    res.writeHead(200,{'Content-Type':mime[path.extname(name)] || 'application/octet-stream'})
    return fs.createReadStream('build/web'+name).pipe(res)
  }
  res.writeHead(404).end()
})
const timer = setTimeout(()=>finish(new Error('Timed out waiting for both clients')),110000)
function finish(err) {
  if (done) return
  done = true
  clearTimeout(timer)
  server.close()
  server.closeAllConnections()
  for (const p of clients) if(p.exitCode === null) p.kill()
  if(err) { console.error(err); process.exitCode = 1 }
  else console.log('PASS Windows / Web')
}
function launch(file,args) {
  const child = spawn(file,args,{windowsHide:true,stdio:'ignore'})
  clients.push(child)
  child.once('error',finish)
  return child
}
function runNative(){
  if(launched || done) return
  launched = true
  const log = path.resolve('build',queue+'.log')
  launch('build/windows/Tanchiki.exe',['--headless','--log-file',log,...flags,'--tank=0']).once('exit',code=>{
    if(done) return
    const text = fs.readFileSync(log,'utf8')
    console.log(text)
    if(code !== 0) return finish(new Error('Native exit '+code))
    results.exe = text
    nativeExit = true
    check()
  })
}
function check(){
  if(!nativeExit || !webOffline || !results.web || done) return
  try {
    const parse = s => s.match(/END host=(\w+) score=\[(\d+), (\d+)\] winner=(\d+) ms=(\d+) stats=\[.*?\] destroyed=(\d+) hash=(\d+) shots=(\d+\/\d+)/).slice(1)
    const [host,a,b,w,...rest] = parse(results.exe)
    const [guest,x,y,v,...other] = parse(results.web)
    assert.equal(guest,String(webHost))
    assert.notEqual(host,guest)
    assert.deepEqual([a,b,...rest],[y,x,...other])
    assert.equal(+v,+w===2 ? 2 : 1-Number(w))
    finish()
  } catch(e) {finish(e)}
}
server.listen(0,'127.0.0.1',()=>{
  if (!webHost) runNative()
  const profile = path.resolve('build','chrome-duel-test')
  launch(browser,['--headless','--no-first-run','--disable-background-networking','--user-data-dir='+profile,
    '--window-size=800,500','http://127.0.0.1:'+server.address().port+'/'])
})
