// Trusted side: holds the token, listens on a Unix socket only.
import http from 'node:http'; import fs from 'node:fs'
const [,,sock,log,up,port]=process.argv; const token=fs.readFileSync(process.env.TOKEN_FILE,'utf8').trim(); const base=`http://127.0.0.1:${port}`
http.createServer((q,s)=>{
  const h={...q.headers,host:new URL(up).host,authorization:`Bearer ${token}`}
  const r=http.request(up+q.url,{method:q.method,headers:h},a=>{fs.appendFileSync(log,`${q.method} ${a.statusCode} ${q.url.split('?')[0]}\n`);s.writeHead(a.statusCode,a.headers);a.pipe(s)})
  r.on('error',e=>{s.writeHead(502);s.end(String(e))});q.pipe(r)
}).listen(sock)
