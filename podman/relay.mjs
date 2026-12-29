// Inside the sandbox: loopback port to the socket, then the scanner.
import net from 'node:net'; import {spawn} from 'node:child_process'
const [,,sock,port,bin,...args]=process.argv
net.createServer(c=>{const u=net.createConnection(sock);c.pipe(u).pipe(c);c.on('error',()=>u.destroy());u.on('error',()=>c.destroy())}).listen(+port,'127.0.0.1',()=>{
  const direct=net.connect({host:'1.1.1.1',port:443,timeout:1500});const go=m=>{direct.destroy();console.log('SANDBOX internet:',m,'| token in env:',(process.env.SONAR_TOKEN??'none'),'| pids visible:',require_pids())
    spawn(bin,args,{stdio:'inherit'}).on('exit',c=>process.exit(c??1))}
  let done=0;const once=m=>{if(!done++)go(m)};direct.on('connect',()=>once('REACHABLE'));direct.on('error',e=>once(e.code));direct.on('timeout',()=>once('timeout'))})
import fs from 'node:fs'; function require_pids(){return fs.readdirSync('/proc').filter(x=>/^\d+$/.test(x)).length}
