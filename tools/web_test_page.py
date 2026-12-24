"""Turns build/webtest into a page with two browser players side by side (host and guest).
Export the WebTest preset first, serve build/ and open /webtest/two.html"""
p='build/webtest/index.html'; s=open(p,encoding='utf8').read()
i=s.index('const GODOT_CONFIG'); j=s.index('\n',i)
s=s[:j]+"""\nconst A=new URLSearchParams(location.search).get('args'); if(A){window.ramiAlways=1; const W=WebSocket; window.WebSocket=class extends W{constructor(...a){super(...a); console.log('WS new '+a[0]); this.addEventListener('message',e=>console.log('WS in '+(e.data.size||e.data.byteLength||e.data.length))); this.addEventListener('close',e=>console.log('WS close '+e.code))} send(d){console.log('WS out '+(d.byteLength||d.length)); super.send(d)}};
const R=RTCPeerConnection; window.RTCPeerConnection=class extends R{constructor(...a){super(...a); console.log('RTC new '+JSON.stringify(a[0])); this.addEventListener('connectionstatechange',()=>console.log('RTC '+this.connectionState)); this.addEventListener('icecandidateerror',e=>console.log('ICE err '+e.errorCode))}}} if(A) GODOT_CONFIG.args=['--',...A.split(',')];"""+s[j:]
open(p,'w',encoding='utf8').write(s)
open('build/webtest/two.html','w').write('''<body style="margin:0;background:#222"><script>
localStorage.removeItem('room'); window.logs=[];
function add(args,tag){const f=document.createElement('iframe'); f.style="width:49.5%;height:98vh;border:0"; f.src='index.html?args='+encodeURIComponent(args); document.body.append(f);
 setInterval(()=>{try{const w=f.contentWindow; if(w.console&&!w.__h&&w.location.search){w.__h=1; for(const k of ['log','error','warn']){const o=w.console[k]; w.console[k]=(...a)=>{logs.push(tag+' '+k+': '+a.join(' ').slice(0,300)); o.apply(w.console,a)}}}}catch(e){}},20)}
const q=new URLSearchParams(location.search).get('x')||'';
add('host,demo,talk,humans=2,name=Amen,for=600'+q,'H'); const w=setInterval(()=>{const r=localStorage.getItem('room'); if(r){clearInterval(w); add('demo,talk,name=Yassine,for=600'+q+',join='+r,'Y')}},300)
</script>''')
