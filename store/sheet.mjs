// node store/sheet.mjs <dir> <out.png>: the six images side by side, as they scroll in the App Store
import {createRequire} from 'module';const require=createRequire((process.env.PW_DIR||process.env.HOME+'/.local/playwright')+'/');
const {chromium}=require('playwright');import path from 'path';
const dir=path.resolve(process.argv[2]),out=process.argv[3];
const b=await chromium.launch({channel:'chrome',headless:true,args:['--allow-file-access-from-files']});
const pg=await b.newPage({viewport:{width:1800,height:640}});
import fs from 'fs';const html=path.join(dir,'_sheet.html');fs.writeFileSync(html,`<body style="margin:0;background:#888;display:flex;gap:10px;padding:10px">${[1,2,3,4,5,6].map(n=>`<img src="${n}.png" style="height:620px;border-radius:14px">`).join('')}</body>`);await pg.goto('file://'+html);
await pg.waitForTimeout(1500);await pg.screenshot({path:out});fs.unlinkSync(html);await b.close();process.exit(0);
