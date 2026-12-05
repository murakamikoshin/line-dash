#!/bin/bash
# contact sheet of a take: one thumbnail every N frames, 8 per row (row r, col c -> frame (r*8+c)*N)
t=$1; n=${2:-30}
ffmpeg -v error -y -framerate 60 -i takes/$t/%05d.jpg -vf "select='not(mod(n\,$n))',scale=200:-1,tile=8x4" -frames:v 1 work/sheet_$t.jpg
