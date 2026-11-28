#!/usr/bin/env python3
"""Builds the playable page.
  index.html = src.html with engine.js + sim.js pasted in (one self-contained page)
  add.js     = add/add.html + add/add.js wrapped for the bridge at the end of the page script
  add.css    = add/add.css
"""
import json,re
src=open('src.html',encoding='utf8').read();eng=open('engine.js',encoding='utf8').read();sim=open('sim.js',encoding='utf8').read()
sim=sim.replace("const LD=require('./engine.js');","");sim=sim[:sim.index('module.exports=')]
open('index.html','w',encoding='utf8').write(src.replace('/*__ENGINE__*/',eng+'\n'+sim))
h=open('add/add.html',encoding='utf8').read();js=open('add/add.js',encoding='utf8').read()
open('add.js','w',encoding='utf8').write("// Line Dash add-on: endless lobby + daily ranking, effects, settings, revive, multiplayer (prototype). Loaded before the page script; the page calls __LD_ADD(bridge).\nwindow.__LD_ADD=function(S){with(S){\ndocument.getElementById('result').insertAdjacentHTML('beforebegin',"+json.dumps(h,ensure_ascii=False)+");\n"+js+"}};\n")
open('add.css','w',encoding='utf8').write(open('add/add.css',encoding='utf8').read())
print('built index.html, add.js, add.css')
