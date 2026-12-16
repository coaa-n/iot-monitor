@echo off
setlocal
rem Pokrece se kroz Windows UAC iz Inno Setup-a.
rem OTVARA PORTOVE SAMO ZA PRIVATE NETWORK I LOCAL SUBNET.
netsh advfirewall firewall add rule name="IoT Monitor Sync API 8765" dir=in action=allow protocol=TCP localport=8765 profile=private remoteip=localsubnet
if errorlevel 1 exit /b 1
netsh advfirewall firewall add rule name="IoT Monitor MQTT LAN 1884" dir=in action=allow protocol=TCP localport=1884 profile=private remoteip=localsubnet
if errorlevel 1 exit /b 1
netsh advfirewall firewall add rule name="IoT Monitor Discovery LAN 37021" dir=in action=allow protocol=UDP localport=37021 profile=private remoteip=localsubnet
if errorlevel 1 exit /b 1
echo IoT Monitor LAN portovi omoguceni SAMO za Private/LocalSubnet mreze.
exit /b 0
