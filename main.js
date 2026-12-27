const {app,BrowserWindow}=require('electron');const {execFileSync,execFile}=require('child_process');
app.setPath('userData',__dirname+'/ud');
const cases={quote:['39s','49'],apostrophe:['39','49'],acute_a:['39','0'],tilde_a:['50s','0'],quote_x:['39s','7'],twice:['39s','39s'],plain:['0','49','11']};
app.whenReady().then(async()=>{
 const w=new BrowserWindow({width:600,height:300});await w.loadFile('i.html');app.focus({steal:true});w.focus();
 await new Promise(r=>setTimeout(r,1200));
 const js=s=>w.webContents.executeJavaScript(s);
 for(const f of (process.env.F||'text,password').split(','))for(const [n,k] of Object.entries(cases)){
  await js(`start(${JSON.stringify(f)})`);await new Promise(r=>setTimeout(r,120));
  await new Promise(r=>execFile(__dirname+'/../key',[String(process.pid),...k],r));await new Promise(r=>setTimeout(r,150));
  const o=await js('end()');console.log(f.padEnd(9),n.padEnd(11),JSON.stringify(o.v),process.env.V?o.log:'');
 }
 console.log('focused',w.isFocused());app.quit();
});
