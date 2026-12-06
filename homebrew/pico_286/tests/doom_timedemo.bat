@echo off
set PATH=C:\FREEDOS\BIN
d:
cd \dosbench\marks\dooms
doom -config min.cfg -timedemo demo3 -nosound > C:\DOOM1.OUT
echo PICO286 DOOM RETURN 1
pause > nul
doom -config min.cfg -timedemo demo3 -nosound > C:\DOOM2.OUT
echo PICO286 DOOM RETURN 2
c:
