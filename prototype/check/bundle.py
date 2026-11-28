#!/usr/bin/env python3
"""bundle.py <tail.js> <out_dir>: writes <out_dir>/node.js and <out_dir>/jsc.js = engine.js + sim.js (no require) + tail."""
import sys,os
here=os.path.dirname(os.path.abspath(__file__));root=os.path.dirname(here)
eng=open(os.path.join(root,'engine.js'),encoding='utf8').read().replace("if(typeof module!=='undefined')module.exports=LD;","")
sim=open(os.path.join(root,'sim.js'),encoding='utf8').read().replace("const LD=require('./engine.js');","");sim=sim[:sim.index('module.exports=')]
tail=open(sys.argv[1],encoding='utf8').read();out=sys.argv[2];pre=sys.argv[3] if len(sys.argv)>3 else ''
body=pre+'\n'+eng+'\n'+sim+'\n'+tail
open(os.path.join(out,'node.js'),'w',encoding='utf8').write('var P=console.log;\n'+body)
open(os.path.join(out,'jsc.js'),'w',encoding='utf8').write('var P=print;\n'+body)
